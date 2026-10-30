import Foundation

let values: [String: String] = [
    "foundationHome": FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath().path,
    "nsHome": URL(fileURLWithPath: NSHomeDirectory()).resolvingSymlinksInPath().path,
    "nsTemporary": URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().path,
    "fileManagerTemporary": FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path,
    "requestedTemporary": ProcessInfo.processInfo.environment["TMPDIR"] ?? "missing"
]
let encoded = try JSONSerialization.data(withJSONObject: values, options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(encoded)
FileHandle.standardOutput.write(Data("\n".utf8))
