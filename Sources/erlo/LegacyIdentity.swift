import Foundation

/// The single product-source home for identifiers retained from the Echo era.
/// These are compatibility values, not current product naming. All other product
/// sources use the current Erlo names.
enum LegacyIdentity {
    static let bundleIdentifier = "com.echo.app"
    static let launchAgentLabel = "com.echo.app"
    static let currentExecutableName = "Erlo"
    static let legacyExecutableName = "Echo"
    static let legacyAppName = "Echo.app"
    static let supportDirectoryName = "Erlo"
    static let legacySupportDirectoryName = "Echo"
    static let logFileName = "erlo_diagnostics.log"
    static let legacyLogFileName = "echo_diagnostics.log"
    static let oldRepositorySlug = "RohanAwhad/superwhisper-clone"
    static let repositorySlug = "RohanAwhad/erlo"
}
