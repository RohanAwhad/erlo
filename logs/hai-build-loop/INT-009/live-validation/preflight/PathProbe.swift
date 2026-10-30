import Foundation

func resolved(_ path: String) -> String {
    URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL.resolvingSymlinksInPath().path
}

func require(_ condition: Bool, _ message: String) {
    guard condition else {
        FileHandle.standardError.write(Data(("FAIL " + message + "\n").utf8))
        exit(2)
    }
}

let arguments = CommandLine.arguments
require(arguments.count == 4, "Expected profile, temporary directory and owned app bundle")
let expectedHome = resolved(arguments[1])
let expectedTemporary = resolved(arguments[2])
let fileManagerHome = resolved(FileManager.default.homeDirectoryForCurrentUser.path)
let nsHome = resolved(NSHomeDirectory())
let temporary = resolved(NSTemporaryDirectory())
let fileManagerTemporary = resolved(FileManager.default.temporaryDirectory.path)
require(fileManagerHome == expectedHome, "Foundation home escaped owned profile: \(fileManagerHome)")
require(nsHome == expectedHome, "NSHomeDirectory escaped owned profile: \(nsHome)")
require(temporary == expectedTemporary && fileManagerTemporary == expectedTemporary, "Temporary directory escaped owned root")
let relativePaths = [
    "Library/Application Support/Echo/config.json", ".zshenv", ".zprofile", ".zshrc",
    ".config/gcloud/application_default_credentials.json", "logs/echo_diagnostics.log",
    "Library/LaunchAgents/com.echo.app.plist"
]
let derivedPaths: [String] = relativePaths.map {
    URL(fileURLWithPath: fileManagerHome, isDirectory: true).appendingPathComponent($0).standardizedFileURL.resolvingSymlinksInPath().path
}
require(derivedPaths.allSatisfy { $0.hasPrefix(expectedHome + "/") }, "A derived live path escaped the owned profile")
let appURL = URL(fileURLWithPath: arguments[3], isDirectory: true).standardizedFileURL.resolvingSymlinksInPath()
guard let bundle = Bundle(url: appURL), let identifier = bundle.bundleIdentifier else {
    require(false, "Owned test bundle cannot be read")
    exit(2)
}
require(identifier.hasPrefix("com.echo.int009.live.") && identifier != "com.echo.app", "Unsafe production bundle identifier")
require(bundle.object(forInfoDictionaryKey: "NSServices") == nil, "Test wrapper must not advertise duplicate Services")
require(bundle.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") is String, "Missing microphone usage description")
let payload: [String: Any] = [
    "result": "PASS", "foundation_home": fileManagerHome, "ns_home": nsHome,
    "temporary_directory": temporary, "derived_paths": derivedPaths,
    "bundle_id": identifier, "app_path": appURL.path,
    "echo_imported_or_launched": false, "personal_config_read": false
]
let encoded = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(encoded)
FileHandle.standardOutput.write(Data("\n".utf8))
