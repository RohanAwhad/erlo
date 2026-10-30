import CoreGraphics
import Foundation

let target = Int(CommandLine.arguments[1])!
let options: CGWindowListOption = [.optionAll]
let list = (CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]) ?? []
var result: [[String: Any]] = []
for info in list {
    guard (info[kCGWindowOwnerPID as String] as? Int) == target else { continue }
    result.append([
        "id": info[kCGWindowNumber as String] ?? 0,
        "name": info[kCGWindowName as String] ?? "",
        "layer": info[kCGWindowLayer as String] ?? -1,
        "onscreen": info[kCGWindowIsOnscreen as String] ?? false,
        "bounds": info[kCGWindowBounds as String] ?? [:]
    ])
}
let data = try JSONSerialization.data(withJSONObject: ["pid": target, "windows": result], options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(data)
FileHandle.standardOutput.write(Data("\n".utf8))
