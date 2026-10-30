import ApplicationServices
import Foundation

func attr(_ e: AXUIElement, _ n: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil
}
func find(_ e: AXUIElement, _ id: String, _ depth: Int = 0) -> AXUIElement? {
    if (attr(e, kAXIdentifierAttribute) as? String) == id { return e }
    guard depth < 16, let kids = attr(e, kAXChildrenAttribute) as? [AXUIElement] else { return nil }
    for kid in kids { if let hit = find(kid, id, depth + 1) { return hit } }
    return nil
}
let pid = pid_t(CommandLine.arguments[1])!
let action = CommandLine.arguments[2]
let target = CommandLine.arguments[3]
let app = AXUIElementCreateApplication(pid)
guard let element = find(app, target) else { print("missing=\(target)"); exit(3) }
switch action {
case "press":
    let result = AXUIElementPerformAction(element, kAXPressAction as CFString)
    print("press=\(target):\(result == .success ? "ok" : "err\(result.rawValue)")")
case "set":
    let value = CommandLine.arguments[4]
    let result = AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, value as CFString)
    print("set=\(target):\(result == .success ? "ok" : "err\(result.rawValue)")")
case "read":
    print(attr(element, kAXValueAttribute) as? String ?? "")
default:
    exit(4)
}
