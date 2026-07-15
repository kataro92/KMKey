import ApplicationServices
import Cocoa
import KMKeyEngine

/// Always-on CGEvent tap when Accessibility is granted.
/// Handles Control+Shift toggle, and Telex typing when VI mode is active.
final class TelexEventTap: @unchecked Sendable {
    static let shared = TelexEventTap()

    private static let injectedMarker: Int64 = 0x4B4D4B59 // "KMKy"

    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var engine = TelexEngine()
    private var lastComposedLength = 0
    private var lastDisplay = ""
    private let stateLock = NSLock()

    /// Injected keyDowns not yet seen by our tap. User keys must wait while this is > 0.
    private var outstandingInjects = 0
    /// Keys typed while a replace/inject is still in flight.
    private var pendingKeys: [(character: Character, capitalize: Bool)] = []
    /// Capitalize the first letter of the current syllable (Shift on first key).
    private var capitalizeSyllable = false
    /// Entire syllable uppercase while Shift is held for following letters.
    private var allCapsSyllable = false

    private var controlShiftWasDown = false

    private init() {}

    var isRunning: Bool { eventTap != nil }

    @discardableResult
    func start() -> Bool {
        if eventTap != nil { return true }

        let mask = CGEventMask(
            (1 << CGEventType.keyDown.rawValue)
                | (1 << CGEventType.keyUp.rawValue)
                | (1 << CGEventType.flagsChanged.rawValue)
        )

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
        resetComposition()
        controlShiftWasDown = false
        outstandingInjects = 0
        pendingKeys.removeAll()
        capitalizeSyllable = false
        allCapsSyllable = false
    }

    @discardableResult
    func enableTelex() -> Bool {
        guard start() else { return false }
        KMKeyLog.info("telex enabled")
        return true
    }

    func disableTelex() {
        resetComposition()
        KMKeyLog.info("telex disabled")
    }

    fileprivate func handle(event: CGEvent, type: CGEventType) -> CGEvent? {
        let markedInjected = event.getIntegerValueField(.eventSourceUserData) == Self.injectedMarker

        // Injected events: deliver to the app, and count down in-flight injects.
        if markedInjected {
            if type == .keyDown {
                noteInjectDelivered()
            }
            return event
        }

        if type == .flagsChanged {
            return handleFlagsChanged(event)
        }

        if type == .keyUp {
            return event
        }

        guard type == .keyDown else { return event }

        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        // Navigation / system keys: never block. Clear composition tracking only.
        if isPassthroughKeyCode(keyCode) {
            clearCompositionTrackingOnly()
            pendingKeys.removeAll()
            return event
        }

        if keyCode == 51 || keyCode == 117 {
            // Fallback: unmarked backspace while injects are outstanding → treat as our inject.
            if outstandingInjects > 0 {
                noteInjectDelivered()
                return event
            }
            return handleBackspace(event: event)
        }

        // Modifier-only Control/Shift
        if flags.contains(.maskControl) && flags.contains(.maskShift)
            && !flags.contains(.maskCommand) && !flags.contains(.maskAlternate) {
            if keyCode == 56 || keyCode == 60 || keyCode == 59 || keyCode == 62 {
                return nil
            }
        }

        guard InputModeController.isVietnamese else { return event }

        // Cmd/Ctrl shortcuts — Shift alone must NOT bypass Telex (uppercase typing).
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            clearCompositionTrackingOnly()
            pendingKeys.removeAll()
            return event
        }

        guard let resolved = resolvedTelexKey(from: event, keyCode: keyCode, flags: flags),
              isPrintableTelexInput(resolved.character) else {
            clearCompositionTrackingOnly()
            pendingKeys.removeAll()
            return event
        }

        // Fallback: unmarked unicode inject (virtualKey 0) while waiting.
        if outstandingInjects > 0, keyCode == 0 {
            noteInjectDelivered()
            return event
        }

        // User typed while backspaces/text are still being delivered — queue it.
        if outstandingInjects > 0 || !pendingKeys.isEmpty {
            pendingKeys.append(resolved)
            return nil
        }

        return process(
            character: resolved.character,
            capitalize: resolved.capitalize,
            originalEvent: event
        )
    }

    private func noteInjectDelivered() {
        guard outstandingInjects > 0 else { return }
        outstandingInjects -= 1
        if outstandingInjects == 0 {
            DispatchQueue.main.async { [weak self] in
                self?.flushPending()
            }
        }
    }

    private func flushPending() {
        while true {
            stateLock.lock()
            guard outstandingInjects == 0, !pendingKeys.isEmpty else {
                stateLock.unlock()
                return
            }
            let next = pendingKeys.removeFirst()
            stateLock.unlock()

            _ = process(
                character: next.character,
                capitalize: next.capitalize,
                originalEvent: nil
            )

            stateLock.lock()
            let blocked = outstandingInjects > 0
            stateLock.unlock()
            if blocked { return }
        }
    }

    /// Arrow, Home/End, PageUp/Down, Escape, F-keys, etc.
    private func isPassthroughKeyCode(_ keyCode: Int64) -> Bool {
        switch keyCode {
        case 123, 124, 125, 126: // left right down up
            return true
        case 115, 119, 116, 121: // home end pageup pagedown
            return true
        case 53: // escape
            return true
        case 48: // tab
            return true
        case 36, 76: // return / keypad enter
            return false
        case 122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111: // F1–F12
            return true
        default:
            return false
        }
    }

    private func isPrintableTelexInput(_ character: Character) -> Bool {
        if character == " " || character == "\t" || character == "\r" || character == "\n" {
            return true
        }
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else {
            return false
        }
        let value = scalar.value
        return value >= 32 && value < 127
    }

    private func handleFlagsChanged(_ event: CGEvent) -> CGEvent? {
        let flags = event.flags
        let controlShiftDown =
            flags.contains(.maskControl)
            && flags.contains(.maskShift)
            && !flags.contains(.maskCommand)
            && !flags.contains(.maskAlternate)

        if controlShiftDown && !controlShiftWasDown {
            controlShiftWasDown = true
            KMKeyLog.info("hotkey Control+Shift detected")
            DispatchQueue.main.async {
                InputModeController.toggle()
            }
        } else if !controlShiftDown {
            controlShiftWasDown = false
        }

        return event
    }

    private func handleBackspace(event: CGEvent) -> CGEvent? {
        guard InputModeController.isVietnamese else { return event }

        stateLock.lock()
        defer { stateLock.unlock() }

        if engine.isEmpty && lastComposedLength == 0 {
            return event
        }

        switch engine.handleBackspace() {
        case .composing(let display):
            if display.isEmpty {
                capitalizeSyllable = false
                allCapsSyllable = false
                replaceComposition(with: "")
                return nil
            }
            let shown = applySyllableCase(display)
            if shown.count + 1 == lastDisplay.count, lastDisplay.hasPrefix(shown) {
                postBackspaces(1)
                lastComposedLength = shown.count
                lastDisplay = shown
                return nil
            }
            replaceComposition(with: shown)
            return nil
        case .noop:
            if lastComposedLength > 0 {
                deletePostedComposition()
                lastDisplay = ""
                capitalizeSyllable = false
                allCapsSyllable = false
                return nil
            }
            return event
        default:
            return event
        }
    }

    /// - Parameter originalEvent: unused for letter output — Chrome (omnibox) mishandles
    ///   mixing real keystrokes with synthetic backspaces (e.g. `los` → `lló`). All VI
    ///   text is synthesized so deletes and inserts share one event source.
    private func process(
        character: Character,
        capitalize: Bool,
        originalEvent: CGEvent?
    ) -> CGEvent? {
        stateLock.lock()
        defer { stateLock.unlock() }

        if character == "\r" || character == "\n" {
            engine.reset()
            lastComposedLength = 0
            lastDisplay = ""
            capitalizeSyllable = false
            allCapsSyllable = false
            return originalEvent
        }

        if character.isLetter {
            if engine.isEmpty {
                capitalizeSyllable = capitalize
                allCapsSyllable = capitalize
            } else if capitalize {
                // Still holding Shift → uppercase the whole syllable.
                allCapsSyllable = true
            } else {
                // Shift released → keep title case only (first letter).
                allCapsSyllable = false
            }
        }

        switch engine.handle(character: character) {
        case .composing(let display):
            let shown = applySyllableCase(display)
            if isSimpleAppend(shown) {
                if let added = shown.last {
                    postText(String(added))
                }
                lastComposedLength = shown.count
                lastDisplay = shown
                return nil
            }
            replaceComposition(with: shown)
            return nil

        case .commit(let text):
            let shown = applySyllableCase(text)
            capitalizeSyllable = false
            allCapsSyllable = false
            if shown.hasPrefix(lastDisplay), shown.count == lastDisplay.count + 1,
               let boundary = shown.last {
                postText(String(boundary))
                lastComposedLength = 0
                lastDisplay = ""
                return nil
            }
            replaceComposition(with: shown)
            lastComposedLength = 0
            lastDisplay = ""
            return nil

        case .passThrough:
            clearCompositionTrackingOnlyUnlocked()
            let out = capitalize ? String(character).uppercased() : String(character)
            postText(out)
            return nil

        case .noop:
            return nil
        }
    }

    private func applySyllableCase(_ text: String) -> String {
        if allCapsSyllable {
            return text.uppercased()
        }
        guard capitalizeSyllable, let first = text.first else { return text }
        return String(first).uppercased() + text.dropFirst()
    }

    private func isSimpleAppend(_ display: String) -> Bool {
        display.count == lastDisplay.count + 1 && display.hasPrefix(lastDisplay)
    }

    /// Prefer deleting only the changed suffix (lo→ló deletes 1, types ó) so flaky
    /// multi-backspace targets like Chrome's omnibox are less likely to leave leftovers.
    private func replaceComposition(with display: String) {
        let shared = commonPrefixLength(lastDisplay, display)
        let deleteCount = max(0, lastComposedLength - shared)
        if deleteCount > 0 {
            postBackspaces(deleteCount)
        }
        let suffix = String(display.dropFirst(shared))
        if !suffix.isEmpty {
            postText(suffix)
        }
        lastComposedLength = display.count
        lastDisplay = display
    }

    private func commonPrefixLength(_ a: String, _ b: String) -> Int {
        var count = 0
        for (left, right) in zip(a, b) {
            guard left == right else { break }
            count += 1
        }
        return count
    }

    private func deletePostedComposition() {
        guard lastComposedLength > 0 else { return }
        postBackspaces(lastComposedLength)
        lastComposedLength = 0
    }

    private func clearCompositionTrackingOnly() {
        stateLock.lock()
        defer { stateLock.unlock() }
        clearCompositionTrackingOnlyUnlocked()
    }

    private func clearCompositionTrackingOnlyUnlocked() {
        engine.reset()
        lastComposedLength = 0
        lastDisplay = ""
        capitalizeSyllable = false
        allCapsSyllable = false
    }

    private func resetComposition() {
        stateLock.lock()
        engine.reset()
        lastComposedLength = 0
        lastDisplay = ""
        capitalizeSyllable = false
        allCapsSyllable = false
        stateLock.unlock()
    }

    private func postText(_ text: String) {
        guard let source = CGEventSource(stateID: .privateState) ?? CGEventSource(stateID: .hidSystemState) else {
            return
        }

        for scalar in text.unicodeScalars {
            var chars = Array(String(scalar).utf16)
            let length = chars.count
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else {
                continue
            }
            keyDown.keyboardSetUnicodeString(stringLength: length, unicodeString: &chars)
            keyUp.keyboardSetUnicodeString(stringLength: length, unicodeString: &chars)
            keyDown.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
            keyUp.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
            outstandingInjects += 1
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
        }
    }

    private func postBackspaces(_ count: Int) {
        guard count > 0 else { return }
        guard let source = CGEventSource(stateID: .privateState) ?? CGEventSource(stateID: .hidSystemState) else {
            return
        }

        for _ in 0..<count {
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: false) else {
                continue
            }
            keyDown.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
            keyUp.setIntegerValueField(.eventSourceUserData, value: Self.injectedMarker)
            outstandingInjects += 1
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
        }
    }

    /// Resolve letter for Telex (always lowercase) plus whether the syllable should start capital.
    private func resolvedTelexKey(
        from event: CGEvent,
        keyCode: Int64,
        flags: CGEventFlags
    ) -> (character: Character, capitalize: Bool)? {
        let shift = flags.contains(.maskShift)
        let caps = flags.contains(.maskAlphaShift)
        let wantUpper = shift != caps

        if let chars = event.unicodeString, let first = chars.first {
            if first.isLetter {
                return (Character(String(first).lowercased()), wantUpper || first.isUppercase)
            }
            return (first, false)
        }

        // Fallback: some Shift keyDowns arrive without unicode at the tap head.
        if let letter = letterFromKeyCode(keyCode) {
            return (letter, wantUpper)
        }

        return nil
    }

    private func letterFromKeyCode(_ keyCode: Int64) -> Character? {
        let map: [Int64: Character] = [
            0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v",
            11: "b", 12: "q", 13: "w", 14: "e", 15: "r", 16: "y", 17: "t",
            31: "o", 32: "u", 34: "i", 35: "p", 37: "l", 38: "j", 40: "k",
            45: "n", 46: "m",
        ]
        return map[keyCode]
    }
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
