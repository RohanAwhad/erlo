import CoreGraphics
import Foundation

let keyCode: CGKeyCode = 61
let hold = Double(CommandLine.arguments[1])!
let source = CGEventSource(stateID: .hidSystemState)
let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)!
down.type = .flagsChanged
down.flags = .maskAlternate
let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)!
up.type = .flagsChanged
up.flags = []
print("synthetic_right_option_down")
down.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: hold)
up.post(tap: .cghidEventTap)
print("synthetic_right_option_up")
