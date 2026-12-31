import Foundation
import ServiceManagement

enum LoginObservedStatus: Equatable, Sendable {
    case enabled
    case disabled
    case requiresApproval
    case unavailable(String)
}

enum LoginBackend: Equatable, Sendable {
    case mainApp
    case legacy(URL)
}

struct LoginObservation: Equatable, Sendable {
    let status: LoginObservedStatus
    let backend: LoginBackend?
}

enum LoginOperation: Equatable, Sendable {
    case loadPreference
    case persistPreference
    case refresh
    case enable
    case disable
}

struct LoginFailure: Error, Equatable, Sendable {
    let operation: LoginOperation
    let reason: String
    let lastObserved: LoginObservation?

    init(operation: LoginOperation, reason: String, lastObserved: LoginObservation? = nil) {
        self.operation = operation
        self.reason = reason
        self.lastObserved = lastObserved
    }
}

struct LoginRequest: Equatable, Sendable {
    let id: UUID
    let revision: UInt64
    let enabled: Bool
}

struct LoginQuery: Equatable, Sendable {
    let id: UUID
    let revision: UInt64
}

enum LoginPending: Equatable, Sendable {
    case saving(LoginRequest)
    case reconciling(LoginRequest)

    var request: LoginRequest {
        switch self {
        case .saving(let request), .reconciling(let request): return request
        }
    }
}

enum LoginEffect: Equatable, Sendable {
    case loadPreference
    case persistPreference(LoginRequest)
    case reconcile(LoginRequest)
    case query(LoginQuery)
}

/// Persistence and OS effects are separate: a saved intention is never an OS observation.
struct LoginPolicy: Equatable, Sendable {
    private(set) var preferenceLoaded = false
    private(set) var isLoadingPreference = false
    private(set) var desired: Bool?
    private(set) var persistedDesired: Bool?
    private(set) var observed: LoginObservation?
    private(set) var failure: LoginFailure?
    private(set) var pending: LoginPending?
    private(set) var query: LoginQuery?
    private(set) var revision: UInt64 = 0
    private(set) var defaultAttempted = false
    private var isSetupComplete = false
    private var queued: LoginRequest?

    var latestRequest: LoginRequest? { queued ?? pending?.request }

    mutating func begin() -> [LoginEffect] {
        guard !preferenceLoaded, !isLoadingPreference else { return [] }
        isLoadingPreference = true
        return [.loadPreference] + refresh()
    }

    mutating func loadPreference(_ result: Result<Bool?, LoginFailure>) -> [LoginEffect] {
        guard !preferenceLoaded else { return [] }
        isLoadingPreference = false
        switch result {
        case .failure(let error):
            recordFailure(error, operation: .loadPreference)
            return []
        case .success(let preference):
            preferenceLoaded = true
            persistedDesired = preference
            if revision == 0 { desired = preference }
            failure = nil
            if queued != nil { return startNextRequest() }
            return applyDefaultIfNeeded()
        }
    }

    mutating func setupReadinessChanged(isComplete: Bool) -> [LoginEffect] {
        isSetupComplete = isComplete
        return applyDefaultIfNeeded()
    }

    mutating func requestEnabled(_ enabled: Bool) -> [LoginEffect] {
        if desired == enabled, latestRequest != nil { return [] }
        defaultAttempted = true
        desired = enabled
        revision += 1
        query = nil
        failure = nil
        queued = LoginRequest(id: UUID(), revision: revision, enabled: enabled)
        return startNextRequest()
    }

    mutating func retry() -> [LoginEffect] {
        guard pending == nil else { return [] }
        if !preferenceLoaded {
            guard !isLoadingPreference else { return [] }
            isLoadingPreference = true
            return [.loadPreference]
        }
        guard let desired else { return refresh() }
        return requestEnabled(desired)
    }

    mutating func refresh() -> [LoginEffect] {
        guard pending == nil, queued == nil, query == nil else { return [] }
        let request = LoginQuery(id: UUID(), revision: revision)
        query = request
        return [.query(request)]
    }

    mutating func completePersistence(
        _ request: LoginRequest,
        result: Result<Void, LoginFailure>
    ) -> [LoginEffect] {
        guard pending == .saving(request) else { return [] }
        pending = nil
        switch result {
        case .failure(let error):
            if queued != nil { return startNextRequest() }
            recordFailure(error, operation: .persistPreference)
            return refresh()
        case .success:
            persistedDesired = request.enabled
            // A newer Off received during saving must not start the obsolete enable.
            if queued != nil { return startNextRequest() }
            pending = .reconciling(request)
            return [.reconcile(request)]
        }
    }

    mutating func completeOperation(
        _ request: LoginRequest,
        result: Result<LoginObservation, LoginFailure>
    ) -> [LoginEffect] {
        guard pending == .reconciling(request) else { return [] }
        pending = nil
        // A retired revision cannot replace the latest request's status or error.
        if queued == nil {
            switch result {
            case .success(let observation):
                observed = observation
                failure = nil
            case .failure(let error):
                recordFailure(error, operation: request.enabled ? .enable : .disable)
            }
        }
        return startNextRequest()
    }

    mutating func completeRefresh(
        _ request: LoginQuery,
        result: Result<LoginObservation, LoginFailure>
    ) -> [LoginEffect] {
        guard query == request, request.revision == revision, pending == nil, queued == nil else {
            return []
        }
        query = nil
        switch result {
        case .success(let observation):
            observed = observation
            if let previous = failure, previous.operation != .refresh {
                failure = LoginFailure(operation: previous.operation, reason: previous.reason, lastObserved: observation)
            } else { failure = nil }
        case .failure(let error): recordFailure(error, operation: .refresh)
        }
        return []
    }

    private mutating func applyDefaultIfNeeded() -> [LoginEffect] {
        guard preferenceLoaded, isSetupComplete, desired == nil, !defaultAttempted else { return [] }
        return requestEnabled(true)
    }

    private mutating func startNextRequest() -> [LoginEffect] {
        guard preferenceLoaded, pending == nil, let request = queued else { return [] }
        queued = nil
        pending = .saving(request)
        return [.persistPreference(request)]
    }

    private mutating func recordFailure(_ error: LoginFailure, operation: LoginOperation) {
        if let observation = error.lastObserved { observed = observation }
        failure = LoginFailure(
            operation: operation, reason: error.reason, lastObserved: error.lastObserved ?? observed
        )
    }
}

@MainActor
protocol LoginItemManaging {
    func status() async -> Result<LoginObservation, LoginFailure>
    func setEnabled(_ enabled: Bool) async -> Result<LoginObservation, LoginFailure>
}

struct LoginSystemFailure: Error, Equatable, Sendable {
    let reason: String

    init(_ reason: String) { self.reason = reason }
    init(_ error: Error) { self.reason = error.localizedDescription }
}

struct LoginBundleInfo: Equatable, Sendable {
    let bundleURL: URL
    let identifier: String
    let packageType: String
    let executableName: String
    let executableURL: URL
    let isExecutable: Bool
}

enum ErloLoginBundle {
    static func isVerified(_ info: LoginBundleInfo, at url: URL) -> Bool {
        isVerified(info, at: url, executableName: LegacyIdentity.currentExecutableName)
    }

    /// Verifies the earlier product-name bundle when retiring a previous-name login agent.
    static func isVerifiedPreviousName(_ info: LoginBundleInfo, at url: URL) -> Bool {
        isVerified(info, at: url, executableName: LegacyIdentity.legacyExecutableName)
    }

    private static func isVerified(_ info: LoginBundleInfo, at url: URL, executableName: String) -> Bool {
        guard url.isFileURL else { return false }
        // readInfo() returns symlink-resolved URLs; normalize the compared URL the
        // same way or an install reached through a symlinked path fails verification.
        let bundle = url.resolvingSymlinksInPath().standardizedFileURL
        guard bundle.pathExtension.lowercased() == "app",
              !bundle.pathComponents.contains(".build"),
              !bundle.pathComponents.contains(".swiftpm"),
              info.bundleURL.resolvingSymlinksInPath().standardizedFileURL == bundle,
              info.identifier == LegacyIdentity.bundleIdentifier, info.packageType == "APPL",
              info.executableName == executableName, info.isExecutable else { return false }
        let executable = bundle.appendingPathComponent("Contents/MacOS/\(executableName)")
        return info.executableURL.isFileURL
            && info.executableURL.resolvingSymlinksInPath().standardizedFileURL == executable
    }

    static func readInfo(at url: URL) -> LoginBundleInfo? {
        guard let bundle = Bundle(url: url), let identifier = bundle.bundleIdentifier,
              let packageType = bundle.object(forInfoDictionaryKey: "CFBundlePackageType") as? String,
              let executableName = bundle.object(forInfoDictionaryKey: "CFBundleExecutable") as? String,
              let executable = bundle.executableURL else { return nil }
        return LoginBundleInfo(
            bundleURL: url.resolvingSymlinksInPath(), identifier: identifier,
            packageType: packageType, executableName: executableName,
            executableURL: executable.resolvingSymlinksInPath(),
            isExecutable: FileManager.default.isExecutableFile(atPath: executable.path)
        )
    }
}

struct LegacyLoginItem: Equatable, Sendable {
    let bundleURL: URL
    let disabled: Bool

    private struct Document: Codable {
        let label: String
        let programArguments: [String]
        let runAtLoad: Bool
        let keepAlive: Bool
        let disabled: Bool?

        enum CodingKeys: String, CodingKey {
            case label = "Label"
            case programArguments = "ProgramArguments"
            case runAtLoad = "RunAtLoad"
            case keepAlive = "KeepAlive"
            case disabled = "Disabled"
        }
    }

    func plistData() -> Result<Data, LoginSystemFailure> {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .xml
        let document = Document(
            label: LegacyIdentity.launchAgentLabel, programArguments: ["/usr/bin/open", bundleURL.path],
            runAtLoad: true, keepAlive: false, disabled: disabled ? true : nil
        )
        return Result { try encoder.encode(document) }.mapError { LoginSystemFailure($0) }
    }

    static func disabledOverride(in output: String) -> Result<Bool?, LoginSystemFailure> {
        let lines = output.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.first == "disabled services = {", lines.last == "}", lines.count >= 2 else {
            return .failure(LoginSystemFailure("Unrecognized launchctl disabled-services response"))
        }
        var observed: Bool?
        for line in lines.dropFirst().dropLast() {
            let fields = line.components(separatedBy: " => ")
            guard fields.count == 2, fields[0].hasPrefix("\""), fields[0].hasSuffix("\""),
                  fields[1] == "true" || fields[1] == "false" else {
                return .failure(LoginSystemFailure("Unrecognized launchctl disabled-services entry"))
            }
            if fields[0] == "\"\(LegacyIdentity.launchAgentLabel)\"" {
                guard observed == nil else { return .failure(LoginSystemFailure("Duplicate Erlo disabled-service override")) }
                observed = fields[1] == "true"
            }
        }
        return .success(observed)
    }

    static func parse(
        _ data: Data, isVerifiedBundle: (URL) -> Bool
    ) -> Result<LegacyLoginItem, LoginSystemFailure> {
        let decoded = Result { try PropertyListSerialization.propertyList(from: data, format: nil) }
        guard case .success(let value) = decoded, let dictionary = value as? [String: Any] else {
            return .failure(LoginSystemFailure("The existing launch agent is not a valid property list"))
        }
        let required: Set<String> = ["Label", "ProgramArguments", "RunAtLoad", "KeepAlive"]
        let keys = Set(dictionary.keys)
        guard keys.isSuperset(of: required), keys.isSubset(of: required.union(["Disabled"])) else {
            return .failure(LoginSystemFailure("The existing launch agent has unrecognized keys"))
        }
        return Result { try PropertyListDecoder().decode(Document.self, from: data) }
            .mapError { LoginSystemFailure("The existing launch agent has invalid field types: \($0.localizedDescription)") }
            .flatMap { document in
                guard document.label == LegacyIdentity.launchAgentLabel, document.programArguments.count == 2,
                      document.programArguments[0] == "/usr/bin/open",
                      document.runAtLoad, !document.keepAlive else {
                    return .failure(LoginSystemFailure("The existing launch agent is not the Erlo installer entry"))
                }
                let path = document.programArguments[1]
                let target = URL(fileURLWithPath: path)
                guard path.hasPrefix("/"), !path.contains("\0"), target.standardizedFileURL.path == path,
                      isVerifiedBundle(target) else {
                    return .failure(LoginSystemFailure("The existing launch agent does not target a verified Erlo app"))
                }
                return .success(LegacyLoginItem(bundleURL: target, disabled: document.disabled ?? false))
            }
    }
}

struct LoginCommand: Equatable, Sendable {
    let executableURL: URL
    let arguments: [String]

    static func legacyStatus(userID: UInt32) -> LoginCommand {
        LoginCommand(executableURL: URL(fileURLWithPath: "/bin/launchctl"), arguments: ["print-disabled", "gui/\(userID)"])
    }

    static func legacySetEnabled(_ enabled: Bool, plistURL: URL) -> LoginCommand {
        LoginCommand(
            executableURL: URL(fileURLWithPath: "/bin/launchctl"),
            arguments: [enabled ? "load" : "unload", "-w", plistURL.path]
        )
    }

}

struct LoginProcessReply: Equatable, Sendable {
    let exitCode: Int32
    let standardOutput: String
    let standardError: String
}

enum LoginServiceStatus: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
    case unknown

    init(_ status: SMAppService.Status) {
        switch status {
        case .notRegistered: self = .notRegistered
        case .enabled: self = .enabled
        case .requiresApproval: self = .requiresApproval
        case .notFound: self = .notFound
        @unknown default: self = .unknown
        }
    }

    var observation: LoginObservedStatus {
        switch self {
        case .notRegistered: return .disabled
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .unavailable("macOS could not find the login service")
        case .unknown: return .unavailable("macOS returned an unknown login service status")
        }
    }
}

@MainActor
struct LoginAdapterDependencies {
    let currentBundleURL: URL
    let userID: UInt32
    let bundleInfo: (URL) -> LoginBundleInfo?
    let readLegacyPlist: (URL) -> Result<Data?, LoginSystemFailure>
    let removeLegacyPlist: (URL) -> Result<Void, LoginSystemFailure>
    let mainAppStatus: () -> LoginServiceStatus
    let legacyStatus: (URL) -> LoginServiceStatus
    let registerMainApp: () -> Result<Void, LoginSystemFailure>
    let unregisterMainApp: () -> Result<Void, LoginSystemFailure>
    let runCommand: (LoginCommand) -> Result<LoginProcessReply, LoginSystemFailure>

    static func live() -> LoginAdapterDependencies {
        LoginAdapterDependencies(
            currentBundleURL: Bundle.main.bundleURL,
            userID: getuid(),
            bundleInfo: ErloLoginBundle.readInfo,
            readLegacyPlist: { url in
                let values = Result { try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) }
                switch values {
                case .failure(let error):
                    let failure = error as NSError
                    if failure.domain == NSCocoaErrorDomain,
                       [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(failure.code) {
                        return .success(nil)
                    }
                    return .failure(LoginSystemFailure(error))
                case .success(let values):
                    guard values.isRegularFile == true, values.isSymbolicLink != true else {
                        return .failure(LoginSystemFailure("The launch agent path is not a regular, non-symbolic file"))
                    }
                    return Result { try Data(contentsOf: url) }.map { Optional($0) }
                        .mapError { LoginSystemFailure($0) }
                }
            },
            removeLegacyPlist: { url in
                guard FileManager.default.fileExists(atPath: url.path) else { return .success(()) }
                return Result { try FileManager.default.removeItem(at: url) }
                    .mapError { LoginSystemFailure($0) }
            },
            mainAppStatus: { LoginServiceStatus(SMAppService.mainApp.status) },
            legacyStatus: { LoginServiceStatus(SMAppService.statusForLegacyPlist(at: $0)) },
            registerMainApp: {
                Result { try SMAppService.mainApp.register() }.mapError { LoginSystemFailure($0) }
            },
            unregisterMainApp: {
                Result { try SMAppService.mainApp.unregister() }.mapError { LoginSystemFailure($0) }
            },
            runCommand: runProcess
        )
    }

    private static func runProcess(_ command: LoginCommand) -> Result<LoginProcessReply, LoginSystemFailure> {
        let process = Process()
        let output = Pipe()
        process.executableURL = command.executableURL
        process.arguments = command.arguments
        process.standardOutput = output
        process.standardError = output
        return Result { try process.run() }.mapError { LoginSystemFailure($0) }.map {
            let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            return LoginProcessReply(
                exitCode: process.terminationStatus, standardOutput: text,
                standardError: process.terminationStatus == 0 ? "" : text
            )
        }
    }
}

@MainActor
final class LoginItemAdapter: LoginItemManaging {
    private let legacyPlistURL: URL
    private let dependencies: LoginAdapterDependencies
    private var lastObserved: LoginObservation?
    private var didAdoptLegacy = false
    private var pendingLegacyRepair = false

    init(legacyPlistURL: URL, dependencies: LoginAdapterDependencies) {
        self.legacyPlistURL = legacyPlistURL
        self.dependencies = dependencies
    }

    static func live() -> LoginItemAdapter {
        LoginItemAdapter(
            legacyPlistURL: FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/LaunchAgents/\(LegacyIdentity.launchAgentLabel).plist"),
            dependencies: .live()
        )
    }

    func status() async -> Result<LoginObservation, LoginFailure> {
        remember(observe(operation: .refresh))
    }

    func setEnabled(_ enabled: Bool) async -> Result<LoginObservation, LoginFailure> {
        let operation: LoginOperation = enabled ? .enable : .disable
        var before = remember(observe(operation: operation))
        guard case .success = before else { return before }
        if pendingLegacyRepair {
            // Both mechanisms are registered: remove the verified Erlo-owned legacy
            // agent first so the switch can actually change the native login item.
            if case .failure(let error) = repairOwnedLegacyConflict() {
                return .failure(LoginFailure(operation: operation, reason: error.reason, lastObserved: lastObserved))
            }
            // The removal was deliberate; without clearing adoption the next observe
            // would report the missing adopted agent and strand the switch as unavailable.
            didAdoptLegacy = false
            before = remember(observe(operation: operation))
        }
        guard case .success(let current) = before else { return before }
        guard let backend = current.backend else {
            return .failure(LoginFailure(operation: operation, reason: unavailableReason(current), lastObserved: current))
        }
        if case .unavailable(let reason) = current.status {
            return .failure(LoginFailure(operation: operation, reason: reason, lastObserved: current))
        }
        if enabled, current.status == .enabled { return before }
        if enabled, current.status == .requiresApproval, backend == .mainApp { return before }
        if !enabled, current.status == .disabled, backend == .mainApp { return before }

        let change: Result<Void, LoginSystemFailure>
        switch backend {
        case .mainApp:
            change = enabled ? dependencies.registerMainApp() : dependencies.unregisterMainApp()
        case .legacy(let url):
            change = reverifiedLegacyMutation(enabled: enabled, plistURL: url)
        }
        let after = remember(observe(operation: operation))
        if case .failure(let error) = change {
            return .failure(LoginFailure(operation: operation, reason: error.reason, lastObserved: lastObserved))
        }
        guard case .success(let observation) = after else { return after }
        if enabled, observation.status == .enabled || observation.status == .requiresApproval { return after }
        if !enabled, observation.status == .disabled { return after }
        return .failure(LoginFailure(
            operation: operation,
            reason: "macOS did not confirm launch at login is \(enabled ? "On" : "Off"): \(unavailableReason(observation))",
            lastObserved: observation
        ))
    }

    private func isVerifiedBundle(_ url: URL) -> Bool {
        guard let info = dependencies.bundleInfo(url) else { return false }
        return ErloLoginBundle.isVerified(info, at: url)
    }

    private func observe(operation: LoginOperation) -> Result<LoginObservation, LoginFailure> {
        pendingLegacyRepair = false
        guard isVerifiedBundle(dependencies.currentBundleURL) else {
            return .success(LoginObservation(status: .unavailable("Available from an installed Erlo app"), backend: nil))
        }
        return dependencies.readLegacyPlist(legacyPlistURL)
            .mapError { LoginFailure(operation: operation, reason: $0.reason, lastObserved: lastObserved) }
            .flatMap { data in
                guard let data else {
                    guard !didAdoptLegacy else {
                        return .success(LoginObservation(
                            status: .unavailable("The adopted Erlo launch agent is missing; no second login mechanism was created"),
                            backend: nil
                        ))
                    }
                    let legacy = dependencies.legacyStatus(legacyPlistURL)
                    guard legacy == .notRegistered || legacy == .notFound else {
                        return .success(LoginObservation(
                            status: .unavailable("A legacy login service may exist without a verified Erlo plist; no second mechanism was created"),
                            backend: nil
                        ))
                    }
                    return .success(LoginObservation(status: dependencies.mainAppStatus().observation, backend: .mainApp))
                }
                let entry = LegacyLoginItem.parse(data, isVerifiedBundle: isVerifiedBundle)
                guard case let .success(owned) = entry else {
                    let reason = entry.failureReason ?? "The existing launch agent is not owned by Erlo"
                    return .success(LoginObservation(status: .unavailable("Conflicting launch agent: \(reason). It was not changed"), backend: nil))
                }
                let main = dependencies.mainAppStatus()
                guard main != .unknown else {
                    return .success(LoginObservation(status: .unavailable("The main-app login state could not be determined; the legacy agent was not changed"), backend: nil))
                }
                guard main == .notRegistered || main == .notFound else {
                    // Both the owned legacy agent and SMAppService.mainApp are registered
                    // (e.g. the legacy installer ran after the native default). Prefer the
                    // native mechanism and repair the owned leftover on the next toggle, so
                    // the switch stays usable instead of being permanently unavailable.
                    pendingLegacyRepair = true
                    return .success(LoginObservation(status: main.observation, backend: .mainApp))
                }
                didAdoptLegacy = true
                let native = dependencies.legacyStatus(legacyPlistURL)
                guard native == .enabled || native == .requiresApproval else {
                    return .success(LoginObservation(status: native.observation, backend: .legacy(legacyPlistURL)))
                }
                // Native eligibility is necessary, but a durable launchd disable still prevents login.
                return execute(.legacyStatus(userID: dependencies.userID))
                    .flatMap { LegacyLoginItem.disabledOverride(in: $0.standardOutput) }
                    .mapError { LoginFailure(operation: operation, reason: $0.reason, lastObserved: lastObserved) }
                    .map { disabled in
                        LoginObservation(status: (disabled ?? owned.disabled) ? .disabled : native.observation,
                                         backend: .legacy(legacyPlistURL))
                    }
            }
    }

    private func execute(_ command: LoginCommand) -> Result<LoginProcessReply, LoginSystemFailure> {
        dependencies.runCommand(command).flatMap { reply in
            guard reply.exitCode == 0 else {
                let reason = reply.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
                return .failure(LoginSystemFailure("launchctl exited \(reply.exitCode)\(reason.isEmpty ? "" : ": \(reason)")"))
            }
            return .success(reply)
        }
    }

    /// Re-reads and re-verifies ownership immediately before launchctl mutates the
    /// plist. This narrows (but cannot fully close, since launchctl re-reads by path)
    /// the window in which a swapped file could be redirected.
    private func reverifiedLegacyMutation(enabled: Bool, plistURL: URL) -> Result<Void, LoginSystemFailure> {
        dependencies.readLegacyPlist(plistURL).flatMap { data in
            guard let data else {
                return .failure(LoginSystemFailure("The Erlo launch agent disappeared before it could be changed"))
            }
            switch LegacyLoginItem.parse(data, isVerifiedBundle: isVerifiedBundle) {
            case .failure(let error):
                return .failure(error)
            case .success:
                return execute(.legacySetEnabled(enabled, plistURL: plistURL)).map { _ in () }
            }
        }
    }

    /// Removes only the verified Erlo-owned legacy agent when the native main-app
    /// item is already registered. Foreign or unrecognized files are never touched.
    private func repairOwnedLegacyConflict() -> Result<Void, LoginSystemFailure> {
        dependencies.readLegacyPlist(legacyPlistURL).flatMap { data in
            guard let data else { return .success(()) }
            switch LegacyLoginItem.parse(data, isVerifiedBundle: isVerifiedBundle) {
            case .failure(let error):
                return .failure(error)
            case .success:
                // An owned plist can exist without a loaded job (disabled earlier, or
                // the job already went away); do not let a redundant unload failure
                // block the deliberate removal. A loaded job is unloaded first so it
                // cannot re-spawn before the file disappears.
                let native = dependencies.legacyStatus(legacyPlistURL)
                guard native == .enabled || native == .requiresApproval else {
                    return dependencies.removeLegacyPlist(legacyPlistURL)
                }
                return execute(.legacySetEnabled(false, plistURL: legacyPlistURL))
                    .flatMap { _ in dependencies.removeLegacyPlist(legacyPlistURL) }
            }
        }
    }

    private func remember(_ result: Result<LoginObservation, LoginFailure>) -> Result<LoginObservation, LoginFailure> {
        if case .success(let observation) = result { lastObserved = observation }
        return result
    }

    private func unavailableReason(_ observation: LoginObservation) -> String {
        switch observation.status {
        case .enabled: return "On"
        case .disabled: return "Off"
        case .requiresApproval: return "Needs approval in System Settings"
        case .unavailable(let reason): return reason
        }
    }
}

private extension Result where Failure == LoginSystemFailure {
    var failureReason: String? {
        if case .failure(let error) = self { return error.reason }
        return nil
    }
}
