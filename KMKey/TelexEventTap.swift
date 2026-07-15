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
    private var pendingCharacters: [Character] = []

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
        pendingCharacters.removeAll()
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
            pendingCharacters.removeAll()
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

        // Cmd/Ctrl shortcuts
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            clearCompositionTrackingOnly()
            pendingCharacters.removeAll()
            return event
        }

        guard let character = character(from: event, keyCode: keyCode, flags: flags),
              isPrintableTelexInput(character) else {
            clearCompositionTrackingOnly()
            pendingCharacters.removeAll()
            return event
        }

        // Fallback: unmarked unicode inject (virtualKey 0) while waiting.
        if outstandingInjects > 0, keyCode == 0 {
            noteInjectDelivered()
            return event
        }

        // User typed while backspaces/text are still being delivered — queue it.
        if outstandingInjects > 0 || !pendingCharacters.isEmpty {
            pendingCharacters.append(character)
            return nil
        }

        return process(character: character, originalEvent: event)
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
            guard outstandingInjects == 0, !pendingCharacters.isEmpty else {
                stateLock.unlock()
                return
            }
            let character = pendingCharacters.removeFirst()
            stateLock.unlock()

            // No original CGEvent for queued keys — always synthesize.
            _ = process(character: character, originalEvent: nil)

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
            if display.count + 1 == lastDisplay.count, lastDisplay.hasPrefix(display) {
                postBackspaces(1)
                lastComposedLength = display.count
                lastDisplay = display
                return nil
            }
            replaceComposition(with: display)
            return nil
        case .noop:
            if lastComposedLength > 0 {
                deletePostedComposition()
                lastDisplay = ""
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
    private func process(character: Character, originalEvent: CGEvent?) -> CGEvent? {
        stateLock.lock()
        defer { stateLock.unlock() }

        if character == "\r" || character == "\n" {
            engine.reset()
            lastComposedLength = 0
            lastDisplay = ""
            return originalEvent
        }

        switch engine.handle(character: character) {
        case .composing(let display):
            if isSimpleAppend(display) {
                if let added = display.last {
                    postText(String(added))
                }
                lastComposedLength = display.count
                lastDisplay = display
                return nil
            }
            replaceComposition(with: display)
            return nil

        case .commit(let text):
            if text.hasPrefix(lastDisplay), text.count == lastDisplay.count + 1,
               let boundary = text.last {
                postText(String(boundary))
                lastComposedLength = 0
                lastDisplay = ""
                return nil
            }
            replaceComposition(with: text)
            lastComposedLength = 0
            lastDisplay = ""
            return nil

        case .passThrough:
            clearCompositionTrackingOnlyUnlocked()
            postText(String(character))
            return nil

        case .noop:
            return nil
        }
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
    }

    private func resetComposition() {
        stateLock.lock()
        engine.reset()
        lastComposedLength = 0
        lastDisplay = ""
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

    private func character(from event: CGEvent, keyCode: Int64, flags: CGEventFlags) -> Character? {
        if let chars = event.unicodeString, let first = chars.first {
            if first.isLetter {
                return Character(String(first).lowercased())
            }
            return first
        }
        return nil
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
