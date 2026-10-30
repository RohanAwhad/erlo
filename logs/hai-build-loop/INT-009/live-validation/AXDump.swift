import ApplicationServices
import Foundation

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}
func describe(_ element: AXUIElement, depth: Int = 0) -> [String] {
    let role = attribute(element, kAXRoleAttribute) as? String ?? "?"
    let title = attribute(element, kAXTitleAttribute) as? String ?? ""
    let value = attribute(element, kAXValueAttribute) as? String ?? ""
    let identifier = attribute(element, kAXIdentifierAttribute) as? String ?? ""
    var line = String(repeating: "  ", count: depth) + role
    if !identifier.isEmpty { line += " id=\(identifier)" }
    if !title.isEmpty { line += " title=\(title)" }
    if !value.isEmpty { line += " value=\(value.prefix(60))" }
    var lines = [line]
    if depth < 14, let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] {
        for child in children { lines += describe(child, depth: depth + 1) }
    }
    return lines
}
let pid = pid_t(CommandLine.arguments[1])!
print(describe(AXUIElementCreateApplication(pid)).joined(separator: "\n"))
