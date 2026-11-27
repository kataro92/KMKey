import ApplicationServices
import Carbon.HIToolbox
import Cocoa
import KMKeyEngine

/// Always-on CGEvent tap when Accessibility is granted.
/// Handles the Control+Shift toggle, and Telex typing when VI mode is active.
///
/// All Vietnamese output is synthesized (backspaces + Unicode text) from one event source so
/// targets like Chrome's omnibox never see real and synthetic keys interleaved. The tap runs on
/// the main run loop, so all state is main-thread only.
final class TelexEventTap: @unchecked Sendable {
    static let shared = TelexEventTap()

    private static let injectedMarker: Int64 = 0x4B4D4B59 // "KMKy"
    /// Injected events not seen back within this window are considered lost.
    private static let staleInjectInterval: CFTimeInterval = 0.35

    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var engine = TelexEngine(options: TypingPreferences.options)
    /// Text of the current word as it is on screen (what we posted).
    private var lastDisplay = ""

    /// Injected keyDowns not yet seen by our tap. User keys wait while this is > 0.
    private var outstandingInjects = 0
    private var lastInjectAt: CFAbsoluteTime = 0
    /// Keys typed while injected events are still in flight.
    private var pendingKeys: [PendingKey] = []

    /// Control+Shift pressed with no other key yet; toggles on release.
    private var hotkeyArmed = false

    private enum PendingKey {
        case character(Character)
        case backspace
        /// Return / Tab: commit the word, then deliver this (copied) event.
        case commitThenForward(CGEvent)
    }

    private init() {
        NotificationCenter.default.addObserver(
            forName: .kmKeyFrontmostAppDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            self?.clearCompositionTracking()
        }
        NotificationCenter.default.addObserver(
            forName: .kmKeyTypingOptionsDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            self?.clearCompositionTracking()
            self?.engine.options = TypingPreferences.options
        }
    }

    var isRunning: Bool { eventTap != nil }

    @discardableResult
    func start() -> Bool {
        if eventTap != nil { return true }
        _ = FrontmostAppTracker.shared

        var mask: CGEventMask = 0
        for type: CGEventType in [
            .keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown,
        ] {
            mask |= CGEventMask(1) << CGEventMask(type.rawValue)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: eventCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            KMKeyLog.error("CGEvent.tapCreate returned nil")
            return false
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        KMKeyLog.info("eventTap started")
        return true
    }

    func stop() {
        KMKeyLog.info("eventTap stop")
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        clearCompositionTracking()
        hotkeyArmed = false
        outstandingInjects = 0
        pendingKeys.removeAll()
    }

    @discardableResult
    func enableTelex() -> Bool {
        guard start() else { return false }
        KMKeyLog.info("telex enabled")
        return true
    }

    func disableTelex() {
        clearCompositionTracking()
        KMKeyLog.info("telex disabled")
    }

    // MARK: Event routing

    fileprivate func handle(event: CGEvent, type: CGEventType) -> CGEvent? {
        // Our own synthesized events: deliver, and count down in-flight injects.
        if event.getIntegerValueField(.eventSourceUserData) == Self.injectedMarker {
            if type == .keyDown {
                noteInjectDelivered()
            }
            return event
        }

        switch type {
        case .flagsChanged:
            return handleFlagsChanged(event)
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            // The caret may have moved: never edit text we can no longer see.
            hotkeyArmed = false
            clearCompositionTracking()
            return event
        case .keyDown:
            break
        default:
            return event
        }

        hotkeyArmed = false
        recoverStaleInjectsIfNeeded()

        let flags = event.flags
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))

        guard InputModeController.isVietnamese, !FrontmostAppTracker.shared.isExcluded else {
            clearCompositionTracking()
            return event
        }

        // Shortcuts — Shift alone must NOT bypass Telex (uppercase typing).
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            clearCompositionTracking()
            pendingKeys.removeAll()
            return event
        }

        if isNavigationKeyCode(keyCode) {
            clearCompositionTracking()
            pendingKeys.removeAll()
            return event
        }

        let isBusy = outstandingInjects > 0 || !pendingKeys.isEmpty

        if keyCode == kVK_Delete {
            if isBusy {
                pendingKeys.append(.backspace)
                return nil
            }
            return handleBackspace(event: event)
        }

        if keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter || keyCode == kVK_Tab {
            if isBusy {
                if let copy = event.copy() {
                    pendingKeys.append(.commitThenForward(copy))
                }
                return nil
            }
            return commitThenForward(event)
        }

        guard let character = resolvedCharacter(from: event, keyCode: keyCode, flags: flags),
              isPrintableASCII(character) else {
            clearCompositionTracking()
            pendingKeys.removeAll()
            return event
        }

        if isBusy {
            pendingKeys.append(.character(character))
            return nil
        }

        return process(character: character, originalEvent: event)
    }

    private func handleFlagsChanged(_ event: CGEvent) -> CGEvent? {
        let flags = event.flags
        let controlShiftDown =
            flags.contains(.maskControl)
            && flags.contains(.maskShift)
            && !flags.contains(.maskCommand)
            && !flags.contains(.maskAlternate)

        if controlShiftDown {
            hotkeyArmed = true
        } else if hotkeyArmed {
            // Toggle on release, and only if no other key was pressed meanwhile, so
            // Control+Shift+<key> shortcuts in other apps keep working.
            hotkeyArmed = false
            KMKeyLog.info("hotkey Control+Shift detected")
            DispatchQueue.main.async {
                InputModeController.toggle()
            }
        }
        return event
    }

    // MARK: Composition

    private func process(character: Character, originalEvent: CGEvent?) -> CGEvent? {
        switch engine.handle(character: character) {
        case .composing(let display):
            render(display)
            return nil

        case .commit(let text):
            render(text)
            lastDisplay = ""
            return nil

        case .passThrough(let text):
            lastDisplay = ""
            if let originalEvent, outstandingInjects == 0 {
                return originalEvent
            }
            postText(text)
            return nil

        case .noop:
            return nil
        }
    }

    private func handleBackspace(event: CGEvent?) -> CGEvent? {
        guard !engine.isEmpty else {
            lastDisplay = ""
            return forward(event, keyCode: CGKeyCode(kVK_Delete))
        }

        switch engine.handleBackspace() {
        case .composing(let display):
            render(display)
            return nil
        default:
            return forward(event, keyCode: CGKeyCode(kVK_Delete))
        }
    }

    /// Return / Enter / Tab end the word (restoring English if needed), then reach the app.
    private func commitThenForward(_ event: CGEvent) -> CGEvent? {
        if case .commit(let text) = engine.commitCurrent(), text != lastDisplay {
            render(text)
        }
        lastDisplay = ""
        if outstandingInjects > 0 {
            postMarked(event)
            return nil
        }
        return event
    }

    /// Delivers `event` now, or — if called from the pending queue — a synthesized key.
    private func forward(_ event: CGEvent?, keyCode: CGKeyCode) -> CGEvent? {
        if let event, outstandingInjects == 0 { return event }
        postKey(keyCode)
        return nil
    }

    /// Updates the screen from `lastDisplay` to `display` by deleting only the changed suffix
    /// (lo → ló deletes 1, types ó) — flaky multi-backspace targets leave fewer leftovers.
    private func render(_ display: String) {
        let shared = zip(lastDisplay, display).prefix(while: { $0 == $1 }).count
        let deleteCount = lastDisplay.count - shared
        for _ in 0..<max(0, deleteCount) {
            postKey(CGKeyCode(kVK_Delete))
        }
        let suffix = String(display.dropFirst(shared))
        if !suffix.isEmpty {
            postText(suffix)
        }
        lastDisplay = display
    }

    private func clearCompositionTracking() {
        engine.reset()
        lastDisplay = ""
    }

    // MARK: In-flight injects

    private func noteInjectDelivered() {
        guard outstandingInjects > 0 else { return }
        outstandingInjects -= 1
        if outstandingInjects == 0, !pendingKeys.isEmpty {
            DispatchQueue.main.async { [weak self] in
                self?.flushPending()
            }
        }
    }

    /// If injected events never came back (e.g. dropped by the system), stop waiting for them —
    /// otherwise every key would be queued forever.
    private func recoverStaleInjectsIfNeeded() {
        guard outstandingInjects > 0,
              CFAbsoluteTimeGetCurrent() - lastInjectAt > Self.staleInjectInterval else { return }
        KMKeyLog.warn("dropping \(outstandingInjects) stale injects")
        outstandingInjects = 0
        flushPending()
    }

    private func flushPending() {
        while outstandingInjects == 0, !pendingKeys.isEmpty {
            let next = pendingKeys.removeFirst()
            switch next {
            case .character(let character):
                _ = process(character: character, originalEvent: nil)
            case .backspace:
                _ = handleBackspace(event: nil)
            case .commitThenForward(let event):
                if case .commit(let text) = engine.commitCurrent(), text != lastDisplay {
                    render(text)
                }
                lastDisplay = ""
                postMarked(event)
            }
        }
    }

    // MARK: Posting

    private func makeSource() -> CGEventSource? {
        CGEventSource(stateID: .privateState) ?? CGEventSource(stateID: .hidSystemState)
    }

    private func postText(_ text: String) {
        guard let source = makeSource() else { return }
        for character in text {
            var chars = Array(String(character).utf16)
            let keyCode = Self.keyCode(for: character)
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
                continue
            }
            keyDown.flags = []
            keyUp.flags = []
            keyDown.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
            keyUp.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
            post(keyDown, keyUp)
        }
    }

    private func postKey(_ keyCode: CGKeyCode) {
        guard let source = makeSource(),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        keyDown.flags = []
        keyUp.flags = []
        post(keyDown, keyUp)
    }

    /// Re-posts a copy of a user event (keeps modifiers, e.g. Shift+Return) after our text.
    private func postMarked(_ event: CGEvent) {
        guard let keyDown = event.copy() else { return }
        keyDown.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
        outstandingInjects += 1
        lastInjectAt = CFAbsoluteTimeGetCurrent()
        keyDown.post(tap: .cghidEventTap)
    }

    private func post(_ keyDown: CGEvent, _ keyUp: CGEvent) {
        keyDown.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
        keyUp.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
        outstandingInjects += 1
        lastInjectAt = CFAbsoluteTimeGetCurrent()
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    /// A plausible physical key for synthesized text. Apps that read key codes instead of the
    /// Unicode string then get the base letter (`ế` → e) rather than keycode 0, which is `a`.
    static func keyCode(for character: Character) -> CGKeyCode {
        let folded = String(character)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
        guard let plain = folded.first else { return CGKeyCode(kVK_ANSI_A) }
        return keyCodes[plain] ?? CGKeyCode(kVK_ANSI_A)
    }

    private static let keyCodes: [Character: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19,
        "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26, "-": 27, "8": 28,
        "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38,
        "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47,
        " ": 49, "`": 50,
    ]

    // MARK: Key decoding

    /// Arrows, Home/End, PageUp/Down, Escape, forward delete, F-keys.
    private func isNavigationKeyCode(_ keyCode: Int) -> Bool {
        switch keyCode {
        case kVK_LeftArrow, kVK_RightArrow, kVK_DownArrow, kVK_UpArrow,
             kVK_Home, kVK_End, kVK_PageUp, kVK_PageDown, kVK_Escape, kVK_ForwardDelete,
             kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
             kVK_F11, kVK_F12, kVK_Help:
            return true
        default:
            return false
        }
    }

    private func isPrintableASCII(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else {
            return false
        }
        return (32..<127).contains(scalar.value)
    }

    /// The typed character with its case (Shift / Caps Lock applied).
    private func resolvedCharacter(from event: CGEvent, keyCode: Int, flags: CGEventFlags) -> Character? {
        if let chars = event.unicodeString, chars.count == 1, let first = chars.first {
            return first
        }
        // Fallback: some Shift keyDowns arrive without unicode at the tap head.
        guard let letter = Self.letterFromKeyCode[keyCode] else { return nil }
        let upper = flags.contains(.maskShift) || flags.contains(.maskAlphaShift)
        return upper ? Character(letter.uppercased()) : letter
    }

    private static let letterFromKeyCode: [Int: Character] = {
        var map: [Int: Character] = [:]
        for (character, code) in keyCodes where character.isLetter {
            map[Int(code)] = character
        }
        return map
    }()
}

private func eventCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<TelexEventTap>.fromOpaque(userInfo).takeUnretainedValue()

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let cgTap = tap.eventTap {
            CGEvent.tapEnable(tap: cgTap, enable: true)
        }
        return Unmanaged.passUnretained(event)
    }

    if let modified = tap.handle(event: event, type: type) {
        return Unmanaged.passUnretained(modified)
    }
    return nil
}

private extension CGEvent {
    var unicodeString: String? {
        var length = 0
        keyboardGetUnicodeString(maxStringLength: 0, actualStringLength: &length, unicodeString: nil)
        guard length > 0 else { return nil }
        var buffer = [UniChar](repeating: 0, count: length)
        keyboardGetUnicodeString(maxStringLength: length, actualStringLength: &length, unicodeString: &buffer)
        return String(utf16CodeUnits: buffer, count: length)
    }
}
