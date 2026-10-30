import AppKit
import ApplicationServices
import Foundation

func attr(_ e: AXUIElement, _ n: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil
}
func find(_ e: AXUIElement, _ title: String, _ depth: Int = 0) -> AXUIElement? {
    if (attr(e, kAXTitleAttribute) as? String) == title { return e }
    guard depth < 12, let kids = attr(e, kAXChildrenAttribute) as? [AXUIElement] else { return nil }
    for kid in kids { if let hit = find(kid, title, depth + 1) { return hit } }
    return nil
}
guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
    FileHandle.standardError.write(Data("dock unavailable\n".utf8)); exit(2)
}
let root = AXUIElementCreateApplication(dock.processIdentifier)
guard let item = find(root, CommandLine.arguments[1]) else {
    FileHandle.standardError.write(Data("dock item not found\n".utf8)); exit(3)
}
let result = AXUIElementPerformAction(item, kAXPressAction as CFString)
print("dock_press=\(result == .success ? "ok" : "error:\(result.rawValue)")")
