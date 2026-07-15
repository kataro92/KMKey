#!/usr/bin/env swift
import Cocoa
import CoreGraphics
import Foundation

/// Types into the focused app via CGEvent (goes through KMKey's event tap).
/// Usage:
///   kmkey_type set VI|EN
///   kmkey_type type <text>
///   kmkey_type cmdl
///   kmkey_type selectall
///   kmkey_type escape

func postKey(_ keyCode: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
    let src = CGEventSource(stateID: .hidSystemState)
    guard let event = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: down) else { return }
    event.flags = flags
    event.post(tap: .cghidEventTap)
}

func tapKey(_ keyCode: CGKeyCode, flags: CGEventFlags = []) {
    postKey(keyCode, down: true, flags: flags)
    postKey(keyCode, down: false, flags: flags)
}

let keyMap: [Character: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
    "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
    "o": 31, "u": 32, "i": 34, "p": 35,
    "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
    " ": 49,
]

func typeText(_ text: String, delayMicros: useconds_t = 60_000) {
    for ch in text.lowercased() {
        guard let keyCode = keyMap[ch] else {
            fputs("unsupported char: \(ch)\n", stderr)
            continue
        }
        tapKey(keyCode)
        usleep(delayMicros)
    }
}

func setMode(_ mode: String) {
    DistributedNotificationCenter.default().postNotificationName(
        Notification.Name("com.kataro92.KMKey.setMode"),
        object: mode,
        userInfo: ["mode": mode],
        deliverImmediately: true
    )
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("usage: kmkey_type set VI|EN | type <text> | cmdl | selectall | escape\n", stderr)
    exit(1)
}

switch args[1] {
case "set":
    guard args.count >= 3 else { exit(1) }
    setMode(args[2])
case "type":
    guard args.count >= 3 else { exit(1) }
    typeText(args[2])
case "cmdl":
    tapKey(37, flags: .maskCommand)
case "selectall":
    tapKey(0, flags: .maskCommand)
case "escape":
    tapKey(53)
case "backspace":
    tapKey(51)
default:
    fputs("unknown command\n", stderr)
    exit(1)
}

usleep(120_000)
