import AppKit
import os
import XCTest

@testable import Echo

final class MainPageViewTests: OfflineTestCase {
    func testConstructorBuildsRetainedSetupWithoutPresentingAWindow() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let window = try XCTUnwrap(controller.window)
            XCTAssertFalse(window.isVisible)
            XCTAssertFalse(window.isKeyWindow)
            XCTAssertFalse(window.isReleasedWhenClosed)
            XCTAssertNotNil(controller.windowWillReturnUndoManager(window))
            for id in ["setup-page", "engine-card", "microphone-card", "keyboard-card", "login-card", "ready-hint"] {
                XCTAssertNotNil(view(id, in: window.contentView), id)
            }
            let scroll: NSScrollView = try control("setup-scroll", in: controller)
            XCTAssertTrue(scroll.hasVerticalScroller)
            XCTAssertFalse(scroll.hasHorizontalScroller)
            let buttons = descendants(window.contentView).compactMap { $0 as? NSButton }
            XCTAssertFalse(buttons.contains { $0.title.localizedCaseInsensitiveContains("Speak") || $0.title.localizedCaseInsensitiveContains("Services") || $0.title == "Start dictating" })
        }
    }

    func testDefaultWindowFitsTheVisibleFrameAndIsCentered() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let window = try XCTUnwrap(controller.window)
            guard let visible = NSScreen.main?.visibleFrame else {
                throw XCTSkip("No screen available to verify window placement")
            }
            XCTAssertLessThanOrEqual(window.frame.height, visible.height)
            XCTAssertLessThanOrEqual(window.frame.width, visible.width)
            XCTAssertTrue(visible.contains(window.frame), "default window must open fully on screen")
            XCTAssertEqual(window.frame.midX, visible.midX, accuracy: 2, "window must be centered, not bottom-left")
        }
    }

    func testRenderIsReadOnlyAndProviderFieldsRetainBothDrafts() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var callbacks = 0
            controller.onDraftEdited = { _ in callbacks += 1 }
            controller.onSaveSettings = { callbacks += 1 }
            controller.onSelectProvider = { _ in callbacks += 1 }
            controller.onTestConnection = { callbacks += 1 }
            controller.onLoginEnabled = { _ in callbacks += 1 }
            controller.onAdvancedChanged = { _ in callbacks += 1 }
            var state = makeState(provider: .openai)
            var draft = state.setup.draft
            draft.apiKey = "synthetic-key"
            draft.project = "synthetic-project"
            draft.location = "global"
            draft.model = "synthetic-gemini-model"
            state.setup.edit(draft)
            controller.render(state)
            let key: NSSecureTextField = try control("openai-api-key", in: controller)
            let project: NSTextField = try control("gemini-project", in: controller)
            XCTAssertFalse(key.isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(project.isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(key.isEditable)
            XCTAssertTrue(key.isSelectable)
            XCTAssertEqual(key.stringValue, draft.apiKey)
            draft.provider = .gemini
            state.setup.edit(draft)
            controller.render(state)
            XCTAssertTrue(key.isHiddenOrHasHiddenAncestor)
            XCTAssertFalse(project.isHiddenOrHasHiddenAncestor)
            XCTAssertEqual(project.stringValue, "synthetic-project")
            XCTAssertEqual(try text("gemini-location", in: controller), "global")
            XCTAssertEqual(try text("gemini-model", in: controller), "synthetic-gemini-model")
            draft.provider = .openai
            state.setup.edit(draft)
            controller.render(state)
            XCTAssertEqual(key.stringValue, "synthetic-key")
            XCTAssertEqual(callbacks, 0)
            XCTAssertFalse(try button("test-connection", in: controller).isEnabled)
            XCTAssertEqual(try text("connection-detail", in: controller), "Save changes to test.")
        }
    }

    func testNativeFieldDelegateAndProviderSaveTestControlsDispatchTypedActions() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState(provider: .gemini)
            controller.render(state)
            var edits: [SetupDraft] = []
            var selections: [TranscriptionProvider] = []
            var saves = 0, tests = 0
            controller.onDraftEdited = { edits.append($0) }
            controller.onSelectProvider = { selections.append($0) }
            controller.onSaveSettings = { saves += 1 }
            controller.onTestConnection = { tests += 1 }
            let field: NSTextField = try control("gemini-project", in: controller)
            field.stringValue = "edited-project"
            field.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: field))
            XCTAssertEqual(edits.count, 1)
            XCTAssertEqual(edits.first?.provider, .gemini)
            XCTAssertEqual(edits.first?.project, "edited-project")
            XCTAssertEqual(edits.first?.apiKey, "fixture-key")
            XCTAssertEqual(edits.first?.location, "global")
            let selector: NSSegmentedControl = try control("provider-selector", in: controller)
            selector.selectedSegment = 0
            XCTAssertTrue(selector.sendAction(selector.action, to: selector.target))
            XCTAssertEqual(selections, [.openai])
            try button("save-settings", in: controller).performClick(nil)
            try button("test-connection", in: controller).performClick(nil)
            XCTAssertEqual(saves, 1)
            XCTAssertEqual(tests, 1)
            state.setup.edit(try XCTUnwrap(edits.first))
            controller.render(state)
            try button("test-connection", in: controller).performClick(nil)
            XCTAssertEqual(tests, 1, "Disabled Test must not dispatch a request")
        }
    }

    func testConnectionRenderingRequiresMatchingReceiptAndQualifiesAPICheck() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            for provider in TranscriptionProvider.allCases {
                var state = makeState(provider: provider)
                controller.render(state)
                XCTAssertEqual(try text("connection-status", in: controller), "Not tested")
                XCTAssertTrue(try button("test-connection", in: controller).isEnabled)
                let request = try XCTUnwrap(state.setup.beginTest())
                controller.render(state)
                XCTAssertEqual(try text("connection-status", in: controller), "Testing…")
                XCTAssertFalse(try button("test-connection", in: controller).isEnabled)
                state.setup.completeTest(request.identity, result: .success(ConnectionReceipt(
                    provider: provider, model: request.config.selectedModel, testedAt: Date(timeIntervalSince1970: 1234))))
                controller.render(state)
                XCTAssertEqual(try text("connection-status", in: controller), "Connected")
                let detail = try text("connection-detail", in: controller)
                XCTAssertTrue(detail.contains("API checked"))
                XCTAssertTrue(detail.contains(request.config.selectedModel))
                XCTAssertTrue(detail.contains("does not verify audio, billing or cursor insertion"))
                var draft = state.setup.draft
                if provider == .openai { draft.apiKey = "changed-fixture-key" } else { draft.project = "changed-project" }
                state.setup.edit(draft)
                controller.render(state)
                XCTAssertEqual(try text("connection-status", in: controller), "Not tested")
                XCTAssertFalse(try button("test-connection", in: controller).isEnabled)
            }
        }
    }

    func testConnectionAndSaveFailuresAreVisibleWithoutSecretCopy() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let failures: [ConnectionFailure] = [.adcMissing, .adcUnreadable, .adcUnsupported, .emptyToken,
                .timeout, .transport, .unsupportedEndpoint, .rejected(statusCode: 403, code: "PERMISSION_DENIED"), .malformedSuccess]
            for failure in failures {
                var state = makeState(provider: .gemini)
                let request = try XCTUnwrap(state.setup.beginTest())
                state.setup.completeTest(request.identity, result: .failure(failure))
                controller.render(state)
                XCTAssertEqual(try text("connection-status", in: controller), "Check failed")
                XCTAssertEqual(try text("connection-detail", in: controller), failure.message)
                XCTAssertFalse(try text("connection-detail", in: controller).contains("fixture-key"))
            }
            for failure in [ConfigPersistenceFailure.invalidExistingConfig, .invalidProviderSettings, .writeFailed] {
                var state = makeState()
                state.setup.savedSettings(.failure(failure))
                controller.render(state)
                let label: NSTextField = try control("save-error", in: controller)
                XCTAssertFalse(label.isHiddenOrHasHiddenAncestor)
                XCTAssertTrue(label.stringValue.contains("Couldn't save"))
                XCTAssertEqual(label.maximumNumberOfLines, 0)
            }
        }
    }

    func testPermissionBranchesAndAllReadinessCountsUseActualState() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            for permission in [MicrophonePermission.notRequested, .denied, .restricted, .unknown, .granted] {
                var state = makeState(connected: true)
                state.microphonePermission = permission
                controller.render(state)
                XCTAssertEqual(try button("request-microphone", in: controller).isHidden, permission.isGranted)
                XCTAssertEqual(try text("microphone-status", in: controller), permission.displayText.capitalized)
            }
            for bits in 0 ..< 32 {
                var state = makeState(connected: bits & 1 != 0)
                state.microphonePermission = bits & 2 != 0 ? .granted : .denied
                state.accessibilityTrusted = bits & 4 != 0
                state.postEventAccess = bits & 4 != 0
                state.inputMonitoringAccess = bits & 8 != 0 ? .granted : .unknown
                state.isMonitoring = bits & 16 != 0
                controller.render(state)
                XCTAssertEqual(try text("readiness-banner", in: controller), state.setupReadiness.guidance)
            }
            var state = makeState(connected: true)
            state.postEventAccess = false
            state.inputMonitoringAccess = .unknown
            state.hotkeyBackendDescription = "poll"
            controller.render(state)
            XCTAssertEqual(state.setupReadiness.remainingSteps, 2)
            XCTAssertEqual(try text("accessibility-status", in: controller), "Needs action")
            XCTAssertTrue(try text("accessibility-detail", in: controller).contains("PostEvent access is missing"))
            XCTAssertTrue(try text("accessibility-detail", in: controller).contains("re-checks"))
            XCTAssertTrue(try text("accessibility-detail", in: controller).contains("saved to the History tab"),
                          "insertion-unavailable guidance describes the real History behavior")
            XCTAssertFalse(try text("accessibility-detail", in: controller).contains("Clipboard-only"),
                           "the removed clipboard fallback is never promised")
            XCTAssertTrue(try text("input-monitoring-detail", in: controller).contains("polling fallback"))
            XCTAssertTrue(try text("hotkey-status", in: controller).contains("backend: poll"))
            state.monitoringIsPending = true
            state.isMonitoring = false
            controller.render(state)
            XCTAssertEqual(try text("readiness-banner", in: controller), "Checking hotkey availability…")
            XCTAssertEqual(try text("hotkey-status", in: controller), "Checking hotkey availability…")
        }
    }

    /// T-006: the row, its Grant button and the hotkey detail follow the observed tri-state, and
    /// the Input Monitoring detail keeps the preserved polling-fallback explanation.
    func testInputMonitoringRowRendersTriStateCopyWithoutHotkeyClaim() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            for access in [InputMonitoringAccess.unknown, .denied, .granted] {
                var state = makeState()
                _ = AppReducer.reduce(state: &state, event: .refreshEnvironment(
                    config: state.config, microphonePermission: .granted, accessibilityTrusted: true,
                    postEventAccess: true, inputMonitoring: access, isMonitoring: true,
                    backendDescription: "poll", runtimeOverride: nil))
                XCTAssertEqual(state.inputMonitoringAccess, access)
                XCTAssertEqual(state.listenEventAccess, access == .granted)
                XCTAssertEqual(state.setupReadiness.blockers.contains(.inputMonitoring), access != .granted)
                controller.render(state)
                XCTAssertEqual(try text("input-monitoring-status", in: controller),
                               access == .granted ? "Granted" : "Needs action")
                XCTAssertEqual(try button("request-input-monitoring", in: controller).isHidden,
                               access == .granted, "Grant is hidden only when granted")
                XCTAssertEqual(try text("input-monitoring-detail", in: controller),
                               PermissionGuidance.inputMonitoringDetail(access: access))
                if access != .granted {
                    XCTAssertTrue(try text("input-monitoring-detail", in: controller).contains("polling fallback"))
                }
            }

            var hotkeyUnavailable = makeState()
            hotkeyUnavailable.isMonitoring = false
            hotkeyUnavailable.monitoringIsPending = false
            hotkeyUnavailable.inputMonitoringAccess = .denied
            controller.render(hotkeyUnavailable)
            XCTAssertTrue(hotkeyUnavailable.setupReadiness.blockers.contains(.hotkey))
            XCTAssertFalse(try text("hotkey-status", in: controller).contains("Input Monitoring"))

            let hotkeyActive = makeState()
            controller.render(hotkeyActive)
            XCTAssertFalse(hotkeyActive.setupReadiness.blockers.contains(.hotkey))
            XCTAssertTrue(try text("hotkey-status", in: controller)
                .contains("Setup checks and runtime fallback availability are separate."))
        }
    }

    func testPermissionAndAdvancedActionsAreExplicitAndDisclosureHasNoIO() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = AppState()
            controller.render(state)
            var actions: [String] = []
            controller.onRequestMicrophone = { actions.append("microphone") }
            controller.onRequestAccessibility = { actions.append("accessibility") }
            controller.onRequestInputMonitoring = { actions.append("input") }
            controller.onRefreshStatus = { actions.append("refresh") }
            controller.onRunDiagnostics = { actions.append("diagnostics") }
            controller.onRunOutputTest = { actions.append("output") }
            controller.onOpenPrivacySettings = { actions.append("privacy") }
            var expansion: [Bool] = []
            controller.onAdvancedChanged = { expansion.append($0) }
            for id in ["request-microphone", "request-accessibility", "request-input-monitoring"] {
                try button(id, in: controller).performClick(nil)
            }
            XCTAssertEqual(actions, ["microphone", "accessibility", "input"])
            try button("advanced-disclosure", in: controller).performClick(nil)
            XCTAssertEqual(expansion, [true])
            XCTAssertEqual(actions.count, 3)
            state.advancedIsExpanded = true
            controller.render(state)
            let advanced: NSView = try control("advanced-content", in: controller)
            XCTAssertFalse(advanced.isHiddenOrHasHiddenAncestor)
            for id in ["refresh-status", "run-diagnostics", "run-output-test", "open-privacy-settings"] {
                try button(id, in: controller).performClick(nil)
            }
            XCTAssertEqual(actions, ["microphone", "accessibility", "input", "refresh", "diagnostics", "output", "privacy"])
            controller.render(state)
            XCTAssertEqual(actions.count, 7, "Render never repeats an action")
            XCTAssertTrue(try text("diagnostics-detail", in: controller).contains("PostEvent: missing"))
            state.advancedIsExpanded = false
            controller.render(state)
            XCTAssertTrue(advanced.isHiddenOrHasHiddenAncestor)
        }
    }

    func testLoginDefaultCanBeExplicitlyDisabledBeforeSetupCompletes() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            state.microphonePermission = .denied
            _ = state.login.loadPreference(.success(nil))
            XCTAssertFalse(state.setupReadiness.isSetupComplete)
            var choices: [Bool] = []
            controller.onLoginEnabled = { choices.append($0) }
            controller.render(state)
            let toggle = try button("login-enabled", in: controller)
            XCTAssertFalse(toggle.allowsMixedState)
            XCTAssertEqual(toggle.state, .on, "The intended default is On, not an observed registration")
            XCTAssertEqual(try text("login-status", in: controller), "Not yet observed")
            XCTAssertTrue(try text("login-detail", in: controller).contains("Defaults on after setup is complete"))
            XCTAssertTrue(choices.isEmpty, "Render must not choose or persist the default")
            toggle.performClick(nil)
            XCTAssertEqual(choices, [false], "One click must explicitly choose Off before setup completes")
            _ = state.login.requestEnabled(try XCTUnwrap(choices.first))
            controller.render(state)
            XCTAssertEqual(toggle.state, .off)
            XCTAssertTrue(try text("login-detail", in: controller).contains("Requested: Off"))
            XCTAssertTrue(state.login.setupReadinessChanged(isComplete: true).isEmpty)
            XCTAssertEqual(state.login.desired, false, "Later readiness cannot overwrite the explicit Off")
        }
    }

    func testLoginDesiredObservedPendingApprovalFailuresAndRetryStayDistinct() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            _ = state.login.loadPreference(.success(false))
            let query = try XCTUnwrap(state.login.refresh().first)
            guard case let .query(identity) = query else { return XCTFail("expected query") }
            _ = state.login.completeRefresh(identity, result: .success(LoginObservation(status: .enabled, backend: .mainApp)))
            controller.render(state)
            XCTAssertEqual(try text("login-status", in: controller), "On")
            XCTAssertTrue(try text("login-detail", in: controller).contains("Requested: Off"))
            let toggle = try button("login-enabled", in: controller)
            XCTAssertEqual(toggle.state, .off)
            var toggles: [Bool] = [], retries = 0
            controller.onLoginEnabled = { toggles.append($0) }
            controller.onRetryLogin = { retries += 1 }
            toggle.performClick(nil)
            XCTAssertEqual(toggles, [true])
            let effects = state.login.requestEnabled(false)
            guard case let .persistPreference(request) = try XCTUnwrap(effects.first) else { return XCTFail("expected persistence") }
            controller.render(state)
            XCTAssertTrue(try text("login-detail", in: controller).contains("Saving preference"))
            XCTAssertEqual(try text("login-status", in: controller), "On")
            _ = state.login.completePersistence(request, result: .success(()))
            _ = state.login.completeOperation(request, result: .failure(LoginFailure(operation: .disable,
                reason: "fixture disable failure", lastObserved: LoginObservation(status: .enabled, backend: .mainApp))))
            controller.render(state)
            XCTAssertEqual(try text("login-status", in: controller), "On")
            XCTAssertTrue(try text("login-detail", in: controller).contains("Couldn't disable — fixture disable failure"))
            XCTAssertFalse(try button("retry-login", in: controller).isHidden)
            try button("retry-login", in: controller).performClick(nil)
            XCTAssertEqual(retries, 1)
            let refresh = state.login.refresh()
            guard case let .query(approvalQuery) = try XCTUnwrap(refresh.first) else { return XCTFail("expected query") }
            _ = state.login.completeRefresh(approvalQuery, result: .success(LoginObservation(status: .requiresApproval, backend: .mainApp)))
            controller.render(state)
            XCTAssertEqual(try text("login-status", in: controller), "Needs approval")
            XCTAssertTrue(try text("login-detail", in: controller).contains("Login Items"))
            guard case let .query(unavailableQuery) = try XCTUnwrap(state.login.refresh().first) else { return XCTFail("expected query") }
            _ = state.login.completeRefresh(unavailableQuery, result: .success(LoginObservation(status: .unavailable("Available from an installed Echo app"), backend: nil)))
            controller.render(state)
            XCTAssertEqual(try text("login-status", in: controller), "Unavailable")
            XCTAssertTrue(try text("login-detail", in: controller).contains("installed Echo app"))
        }
    }

    func testLongKeyAndDynamicCopyStayInsideScrollableMinimumLayout() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let window = try XCTUnwrap(controller.window)
            window.setContentSize(NSSize(width: 640, height: 560))
            for provider in TranscriptionProvider.allCases {
                var state = makeState(provider: provider)
                var draft = state.setup.draft
                draft.apiKey = String(repeating: "synthetic-", count: 400)
                draft.project = String(repeating: "synthetic-project-", count: 40)
                draft.model = String(repeating: "synthetic-model-", count: 40)
                state.setup.edit(draft)
                state.advancedIsExpanded = true
                state.diagnosticsText = String(repeating: "Long actionable diagnostics detail. ", count: 24)
                _ = state.login.loadPreference(.failure(LoginFailure(operation: .loadPreference,
                    reason: String(repeating: "Long actionable preference error. ", count: 12))))
                controller.render(state)
                let key: NSTextField = try control("openai-api-key", in: controller)
                let scroll: NSScrollView = try control("setup-scroll", in: controller)
                let document = try XCTUnwrap(scroll.documentView)
                document.layoutSubtreeIfNeeded()
                if provider == .openai { XCTAssertEqual(key.frame.width, 460, accuracy: 0.5) }
                XCTAssertLessThanOrEqual(document.frame.width, scroll.contentView.bounds.width + 1)
                XCTAssertGreaterThan(document.frame.height, scroll.contentView.bounds.height)
                let fields = provider == .openai ? ["openai-api-key"] : ["gemini-project", "gemini-location", "gemini-model"]
                for id in ["engine-card", "microphone-card", "keyboard-card", "login-card", "ready-hint", "runtime-feedback", "diagnostics-detail", "login-detail"] + fields {
                    let child = try XCTUnwrap(view(id, in: document))
                    let bounds = child.convert(child.bounds, to: document)
                    XCTAssertGreaterThanOrEqual(bounds.minX, -1, id)
                    XCTAssertLessThanOrEqual(bounds.maxX, document.bounds.width + 1, id)
                    XCTAssertGreaterThan(bounds.height, 0, id)
                    XCTAssertLessThanOrEqual(bounds.maxY, document.bounds.height + 1, id)
                }
                let detail: NSTextField = try control("diagnostics-detail", in: controller)
                XCTAssertEqual(detail.maximumNumberOfLines, 0)
                XCTAssertEqual(detail.lineBreakMode, .byWordWrapping)
                XCTAssertGreaterThan(detail.frame.height, detail.font?.pointSize ?? 13)
            }
        }
    }

    func testNativeHeadingAndGroupedColumnAreCenteredAtMinimumAndDefaultWidthsBlockedAndReady() async throws {
        try await MainActor.run {
            for width in [CGFloat(640), CGFloat(700)] {
                for provider in TranscriptionProvider.allCases {
                    for ready in [false, true] {
                        let controller = EchoWindowController()
                        let window = try XCTUnwrap(controller.window)
                        window.setContentSize(NSSize(width: width, height: 560))
                        var state = makeState(provider: provider, connected: ready)
                        if !ready {
                            state.microphonePermission = .denied
                            state.accessibilityTrusted = false
                            state.postEventAccess = false
                            state.inputMonitoringAccess = .unknown
                            state.isMonitoring = false
                            state.advancedIsExpanded = true
                        }
                        controller.render(state)
                        window.contentView?.layoutSubtreeIfNeeded()
                        let scroll: NSScrollView = try control("setup-scroll", in: controller)
                        let document = try XCTUnwrap(scroll.documentView)
                        document.layoutSubtreeIfNeeded()
                        let column: NSStackView = try control("setup-column", in: controller)
                        XCTAssertEqual(column.alignment, .leading, "supported native vertical-stack alignment")
                        let columnFrame = column.convert(column.bounds, to: document)
                        XCTAssertEqual(columnFrame.midX, document.bounds.midX, accuracy: 0.5)
                        for id in ["setup-title", "setup-subtitle"] {
                            let field: NSTextField = try control(id, in: controller)
                            let frame = field.convert(field.bounds, to: document)
                            XCTAssertEqual(field.alignment, .center)
                            XCTAssertEqual(frame.midX, document.bounds.midX, accuracy: 0.5, id)
                            XCTAssertFalse(field.hasAmbiguousLayout, id)
                            print("NATIVE_LAYOUT width=\(width) provider=\(provider.rawValue) ready=\(ready) id=\(id) center=\(frame.midX) documentCenter=\(document.bounds.midX)")
                        }
                        for id in ["engine-card", "microphone-card", "keyboard-card", "login-card"] {
                            let child = try XCTUnwrap(view(id, in: document))
                            let frame = child.convert(child.bounds, to: document)
                            XCTAssertEqual(frame.minX, columnFrame.minX, accuracy: 0.5, id)
                            XCTAssertLessThanOrEqual(frame.maxX, columnFrame.maxX + 0.5, id)
                            XCTAssertGreaterThan(frame.height, 0, id)
                            XCTAssertFalse(child.hasAmbiguousLayout, id)
                        }
                        if provider == .openai {
                            let key: NSSecureTextField = try control("openai-api-key", in: controller)
                            XCTAssertEqual(key.frame.width, 460, accuracy: 0.5)
                            let frame = key.convert(key.bounds, to: document)
                            XCTAssertEqual(frame.midX, document.bounds.midX, accuracy: 0.5)
                            if (width == 640 && !ready) || (width == 700 && ready) {
                                let bitmap = try XCTUnwrap(document.bitmapImageRepForCachingDisplay(in: document.bounds))
                                document.cacheDisplay(in: document.bounds, to: bitmap)
                                let image = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                                let path = TestPaths.root.appendingPathComponent("native-setup-\(Int(width))-\(ready ? "ready" : "blocked")-\(UUID().uuidString).png")
                                try image.write(to: path)
                                print("NATIVE_RENDER \(path.path)")
                            }
                        }
                        XCTAssertGreaterThan(document.bounds.height, scroll.contentView.bounds.height)
                        XCTAssertFalse(window.isVisible, "offscreen layout/render does not show or activate the app")
                    }
                }
            }
        }
    }

    func testTypedRuntimeOutcomeDoesNotReplaceSetupOrLoseClipboardFailureDistinction() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let originalContent = controller.window?.contentView
            var state = makeState(connected: true)
            let generation = UUID(), session = UUID()
            let savedEntry = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 5), text: "saved")
            state.dictation.replaceController(generation)
            let cases: [(DictationPhase, DictationOutcome?, String)] = [
                (.recording, nil, "Recording"), (.transcribing, nil, "Transcribing"),
                (.idle, .output(insertion: .inserted, history: .saved(savedEntry)), "inserted at the cursor"),
            ]
            for (index, item) in cases.enumerated() {
                state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                    sequence: UInt64(index + 1), phase: item.0, elapsedSeconds: 1, normalizedLevel: nil,
                    engineLabel: "Pinned", outcome: item.1))
                controller.render(state)
                XCTAssertTrue(controller.window?.contentView === originalContent)
                XCTAssertTrue(try text("runtime-feedback", in: controller).contains(item.2))
            }
            state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                sequence: 4, phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "Pinned",
                outcome: .output(insertion: .notInserted(.postEventAccessMissing), history: .saved(savedEntry))))
            controller.render(state)
            let unavailableFeedback = try text("runtime-feedback", in: controller)
            XCTAssertTrue(unavailableFeedback.contains("saved to history"))
            XCTAssertTrue(unavailableFeedback.contains("Accessibility/PostEvent"))
            XCTAssertFalse(unavailableFeedback.contains("copied"))

            state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                sequence: 5, phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "Pinned",
                outcome: .output(insertion: .inserted, history: .failed(.writeFailed))))
            controller.render(state)
            let failedFeedback = try text("runtime-feedback", in: controller)
            XCTAssertTrue(failedFeedback.contains("inserted at the cursor"))
            XCTAssertTrue(failedFeedback.contains("history save failed"))
            XCTAssertFalse(failedFeedback.contains("saved to history"))
            XCTAssertFalse(failedFeedback.contains("copied"))
            XCTAssertFalse(controller.window?.isVisible ?? true)
        }
    }

    func testReadyHintIsNonActionable() async throws {
        let ledger = ViewActionLedger()
        try await MainActor.run {
            let controller = EchoWindowController()
            let window = try XCTUnwrap(controller.window)
            let content = try XCTUnwrap(window.contentView)
            let closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: nil
            ) { _ in ledger.record("window-close") }
            defer { NotificationCenter.default.removeObserver(closeObserver) }
            controller.onSaveSettings = { ledger.record("save") }
            controller.onTestConnection = { ledger.record("test") }
            controller.onRunOutputTest = { ledger.record("output-test") }
            controller.onRequestMicrophone = { ledger.record("microphone-request") }
            for ready in [false, true, false] {
                var state = makeState()
                if !ready { state.microphonePermission = .denied }
                controller.render(state)
                let hint: NSTextField = try control("ready-hint", in: controller)
                XCTAssertEqual(hint.stringValue.contains("Ready — hold right Option"), ready)
                XCTAssertNil(hint.target)
                XCTAssertNil(hint.action)
                XCTAssertTrue(hint.gestureRecognizers.isEmpty)
                XCTAssertFalse(hint.isEditable)
                XCTAssertFalse(hint.isSelectable)
                XCTAssertFalse(descendants(content).compactMap { $0 as? NSButton }.contains { $0.title == "Start dictating" })
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown,
                    location: hint.convert(NSPoint(x: hint.bounds.midX, y: hint.bounds.midY), to: nil),
                    modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber, context: nil,
                    eventNumber: 1, clickCount: 1, pressure: 1))
                hint.mouseDown(with: event)
                XCTAssertTrue(window.contentView === content)
                XCTAssertTrue(controller.window === window)
                XCTAssertFalse(window.isVisible, "Offscreen test must never show the setup window")
            }
            XCTAssertTrue(ledger.snapshot().actions.isEmpty)
        }
        XCTAssertEqual(ledger.snapshot().starts, 0)
        XCTAssertEqual(ledger.snapshot().outputs, 0)
        let fakeURL = TestPaths.root.appendingPathComponent("not-created-ui-recording.m4a")
        let actor = DictationController(dependencies: DictationDependencies(
            startRecording: { ledger.lock.withLock { $0.starts += 1 }; return true },
            stopRecording: { ledger.record("stop"); return fakeURL },
            transcribe: { _ in .success(" fixture transcript ") },
            outputText: { _ in ledger.lock.withLock { $0.outputs += 1 }; return .inserted },
            recordTranscript: { text, date in
                .success(TranscriptionHistoryEntry(recordedAt: date, text: text))
            },
            now: { Date(timeIntervalSince1970: ledger.snapshot().time) }, byteCount: { _ in 100 },
            removeFile: { _ in ledger.record("remove") }
        ), onUpdate: { update in ledger.lock.withLock { $0.phases.append(update.phase) } }, onStatus: { _ in })
        await actor.handleKeyDown()
        ledger.lock.withLock { $0.time = 11 }
        await actor.handleKeyUp()
        await actor.shutdown()
        XCTAssertEqual(ledger.snapshot().starts, 1, "Only injected right-Option down enters the recording actor")
        XCTAssertEqual(ledger.snapshot().outputs, 1)
        XCTAssertEqual(ledger.snapshot().phases, [.recording, .transcribing, .idle])
    }

    func testHUDUsesNativeNonactivatingPanelAndInjectedPresentationOnly() async throws {
        try await MainActor.run {
            var shown = 0, hidden = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in hidden += 1 })
            XCTAssertTrue(hud.panel.styleMask.contains(.nonactivatingPanel))
            XCTAssertTrue(hud.panel.isFloatingPanel)
            XCTAssertEqual(hud.panel.level, .floating)
            XCTAssertTrue(hud.panel.ignoresMouseEvents)
            XCTAssertFalse(hud.panel.canBecomeKey)
            XCTAssertFalse(hud.panel.canBecomeMain)
            XCTAssertFalse(hud.panel.acceptsFirstResponder)
            XCTAssertFalse(hud.panel.hidesOnDeactivate)
            XCTAssertTrue(descendants(hud.panel.contentView).compactMap { $0 as? NSButton }.isEmpty)
            XCTAssertEqual(shown, 0)
            var projection = DictationProjection()
            hud.render(projection)
            XCTAssertEqual(hidden, 0)
            let generation = UUID(), session = UUID()
            projection.replaceController(generation)
            for (index, level) in [Float(0), 0.25, 1].enumerated() {
                projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                    sequence: UInt64(index + 1), phase: .recording, elapsedSeconds: Double(index) * 32.5,
                    normalizedLevel: level, engineLabel: "Gemini · pinned-model", outcome: nil))
                hud.render(projection)
            }
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(try XCTUnwrap(view("recording-elapsed", in: hud.panel.contentView) as? NSTextField).stringValue, "1:05")
            XCTAssertEqual(try XCTUnwrap(view("recording-engine", in: hud.panel.contentView) as? NSTextField).stringValue, "Gemini · pinned-model")
            XCTAssertEqual(try XCTUnwrap(view("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView).levels, [0, 0.25, 1])
            XCTAssertTrue(try XCTUnwrap(view("recording-release-hint", in: hud.panel.contentView) as? NSTextField).stringValue.contains("Release to transcribe"))
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                sequence: 4, phase: .transcribing, elapsedSeconds: 65, normalizedLevel: nil,
                engineLabel: "Gemini · pinned-model", outcome: nil))
            hud.render(projection)
            XCTAssertFalse(hud.isPresented)
            XCTAssertEqual(hidden, 1)
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session,
                sequence: 2, phase: .recording, elapsedSeconds: 1, normalizedLevel: 1, engineLabel: "stale", outcome: nil))
            hud.render(projection)
            XCTAssertEqual(shown, 1)
            projection.replaceController(nil)
            hud.render(projection)
            hud.hide()
            XCTAssertEqual(hidden, 1)
            XCTAssertFalse(hud.panel.isVisible, "Spies must prevent actual window presentation")
        }
    }

    func testHUDRetirementAndFailedStartNeverShowAndElapsedIsBounded() async throws {
        try await MainActor.run {
            var shown = 0, hidden = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in hidden += 1 })
            var projection = DictationProjection()
            let old = UUID(), session = UUID()
            projection.replaceController(old)
            projection.accept(DictationUpdate(controllerGeneration: old, sessionID: session, sequence: 1,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "not-started", outcome: .failedToStart))
            hud.render(projection)
            XCTAssertEqual(shown, 0)
            let current = UUID()
            projection.replaceController(current)
            projection.accept(DictationUpdate(controllerGeneration: old, sessionID: UUID(), sequence: 99,
                phase: .recording, elapsedSeconds: 2, normalizedLevel: 1, engineLabel: "retired", outcome: nil))
            hud.render(projection)
            XCTAssertEqual(shown, 0)
            projection.accept(DictationUpdate(controllerGeneration: current, sessionID: UUID(), sequence: 1,
                phase: .recording, elapsedSeconds: -.infinity, normalizedLevel: nil, engineLabel: "OpenAI · current", outcome: nil))
            hud.render(projection)
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(try XCTUnwrap(view("recording-elapsed", in: hud.panel.contentView) as? NSTextField).stringValue, "0:00")
            projection.replaceController(nil)
            hud.render(projection)
            XCTAssertEqual(hidden, 1)
            XCTAssertFalse(hud.isPresented)
        }
    }

    func testHistoryTabShowsNewestFirstTilesAndCopyButtons() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState(connected: true)
            state.selectedMainTab = .history
            let storeURL = TestPaths.root.appendingPathComponent("history-tiles-\(UUID().uuidString).json")
            let longText = "first line\nsecond line — Unicode ✅ 🎙️\n"
                + String(repeating: "long transcript segment. ", count: 24)
            let newest = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1_700_000_100), text: longText)
            let older = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1_700_000_000), text: "older shorter text")
            state.history.apply(TranscriptionHistorySnapshot(entries: [newest, older], cap: 1000,
                                                             condition: .readable, fileURL: storeURL))
            state.history.statusText = HistoryStatusText.copySucceeded
            var copied: [TranscriptionHistoryEntry] = []
            var cleared = 0
            controller.onHistoryCopy = { copied.append($0) }
            controller.onHistoryClear = { cleared += 1 }
            controller.render(state)

            let page: NSView = try control("history-page", in: controller)
            XCTAssertFalse(page.isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(try control("setup-scroll", in: controller).isHiddenOrHasHiddenAncestor)
            for id in ["setup-scroll", "setup-column", "engine-card", "microphone-card", "keyboard-card",
                       "login-card", "ready-hint"] {
                XCTAssertNotNil(view(id, in: controller.window?.contentView), id)
            }
            let tiles = descendants(page).filter { $0.identifier?.rawValue.hasPrefix("history-tile-") == true }
            XCTAssertEqual(tiles.map { $0.identifier?.rawValue },
                           ["history-tile-\(newest.id.uuidString)", "history-tile-\(older.id.uuidString)"],
                           "newest entry is the first tile")
            XCTAssertEqual(try text("history-text-\(newest.id.uuidString)", in: controller), longText,
                           "tile text is the full stored text, including long and multiline content")
            XCTAssertEqual(try text("history-text-\(older.id.uuidString)", in: controller), older.text)
            let textLabel: NSTextField = try control("history-text-\(newest.id.uuidString)", in: controller)
            XCTAssertFalse(textLabel.isEditable)
            XCTAssertFalse(textLabel.isSelectable)
            XCTAssertEqual(textLabel.maximumNumberOfLines, 0)
            XCTAssertEqual(textLabel.lineBreakMode, .byWordWrapping)
            for entry in [newest, older] {
                let time: NSTextField = try control("history-time-\(entry.id.uuidString)", in: controller)
                XCTAssertEqual(time.stringValue, entry.recordedAt.formatted(date: .abbreviated, time: .shortened))
                XCTAssertTrue(try button("history-copy-\(entry.id.uuidString)", in: controller).isEnabled)
            }
            XCTAssertEqual(try text("history-count", in: controller), "2 of 1000 entries")
            XCTAssertFalse(try control("history-count", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertEqual(try text("history-status", in: controller), HistoryStatusText.copySucceeded)
            XCTAssertTrue(try button("history-clear", in: controller).isEnabled)

            try button("history-copy-\(older.id.uuidString)", in: controller).performClick(nil)
            XCTAssertEqual(copied, [older], "Copy dispatches exactly that tile's entry")
            XCTAssertFalse(FileManager.default.fileExists(atPath: storeURL.path),
                           "the view copy callback performs no store or file I/O")
            try button("history-clear", in: controller).performClick(nil)
            XCTAssertEqual(cleared, 1, "Clear dispatches its callback")

            let buttons = descendants(controller.window?.contentView).compactMap { $0 as? NSButton }
            XCTAssertFalse(buttons.contains {
                $0.title.localizedCaseInsensitiveContains("speak")
                    || $0.title.localizedCaseInsensitiveContains("services")
                    || $0.title == "Start dictating"
            }, "the History tab exposes no Speak/Services/Start-dictating control")
            XCTAssertFalse(controller.window?.isVisible ?? true)
        }
    }

    func testHistoryTabEmptyAndUnreadableStatesDisableClear() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            state.selectedMainTab = .history
            let storeURL = TestPaths.root.appendingPathComponent("history-run-owned-\(UUID().uuidString).json")
            state.history.apply(TranscriptionHistorySnapshot(entries: [], cap: 1000, condition: .readable, fileURL: storeURL))
            controller.render(state)
            let empty: NSTextField = try control("history-empty", in: controller)
            XCTAssertFalse(empty.isHiddenOrHasHiddenAncestor)
            XCTAssertEqual(empty.stringValue,
                           "No transcriptions yet. Hold your dictation shortcut to dictate; transcripts appear here.",
                           "R-007: the History empty state stays binding-neutral")
            XCTAssertEqual(try text("history-count", in: controller), "0 of 1000 entries")
            XCTAssertFalse(try button("history-clear", in: controller).isEnabled, "Clear is disabled when history is empty")
            XCTAssertTrue(try control("history-unreadable", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(descendants(try control("history-page", in: controller))
                .filter { $0.identifier?.rawValue.hasPrefix("history-tile-") == true }.isEmpty)

            state.history.apply(TranscriptionHistorySnapshot(entries: [], cap: 1000, condition: .unreadable, fileURL: storeURL))
            controller.render(state)
            let banner: NSTextField = try control("history-unreadable", in: controller)
            XCTAssertFalse(banner.isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(banner.stringValue.contains(storeURL.path), "the banner names the projection's resolved path")
            XCTAssertFalse(banner.stringValue.contains(TranscriptionHistoryStore.defaultFileURL.path),
                           "the banner never hard-codes the production default")
            XCTAssertTrue(try control("history-count", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(try control("history-empty", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertFalse(try button("history-clear", in: controller).isEnabled, "Clear is disabled when the store is unreadable")
            controller.render(state)
            XCTAssertEqual(try text("history-unreadable", in: controller), banner.stringValue,
                           "a repeated render is stable")
        }
    }

    func testHistoryRenderPerformsNoIOAndRebuildsOnlyWhenEntriesChange() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            state.selectedMainTab = .history
            let directory = try TestPaths.makeDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let storeURL = directory.appendingPathComponent("transcription-history.json")
            let newest = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1_700_000_100), text: "newest")
            let older = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1_700_000_000), text: "older")
            state.history.apply(TranscriptionHistorySnapshot(entries: [newest, older], cap: 1000,
                                                             condition: .readable, fileURL: storeURL))
            var ledger: [String] = []
            controller.onHistoryCopy = { _ in ledger.append("copy") }
            controller.onHistoryClear = { ledger.append("clear") }
            controller.onMainTabChanged = { _ in ledger.append("tab") }
            controller.render(state)
            let newestTile: NSView = try control("history-tile-\(newest.id.uuidString)", in: controller)
            let olderTile: NSView = try control("history-tile-\(older.id.uuidString)", in: controller)
            let newestText: NSTextField = try control("history-text-\(newest.id.uuidString)", in: controller)
            XCTAssertFalse(FileManager.default.fileExists(atPath: storeURL.path),
                           "render never creates or reads the history file")

            controller.render(state)
            controller.render(state)
            XCTAssertTrue(try control("history-tile-\(newest.id.uuidString)", in: controller) === newestTile,
                          "an unchanged entry-id list rebuilds no tile")
            XCTAssertTrue(try control("history-tile-\(older.id.uuidString)", in: controller) === olderTile)
            XCTAssertTrue(try control("history-text-\(newest.id.uuidString)", in: controller) === newestText)
            XCTAssertFalse(FileManager.default.fileExists(atPath: storeURL.path))
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [],
                           "render performs no file I/O")
            XCTAssertTrue(ledger.isEmpty, "render dispatches no copy, clear or tab action")

            let replacement = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1_700_000_200),
                                                         text: "replacement")
            state.history.entries = [replacement, newest]
            controller.render(state)
            XCTAssertNil(view("history-tile-\(older.id.uuidString)", in: controller.window?.contentView),
                         "a removed entry's tile is disposed")
            XCTAssertNotNil(view("history-tile-\(replacement.id.uuidString)", in: controller.window?.contentView))
            XCTAssertTrue(try control("history-tile-\(newest.id.uuidString)", in: controller) !== newestTile,
                          "a changed entry-id list rebuilds the tiles")
            XCTAssertTrue(ledger.isEmpty)
        }
    }

    func testTabSelectorDefaultsToSetupAndDispatchesOnlyOnUserAction() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            let selector: NSSegmentedControl = try control("main-tab-selector", in: controller)
            XCTAssertEqual(selector.segmentCount, 2)
            XCTAssertEqual(selector.label(forSegment: 0), "Setup")
            XCTAssertEqual(selector.label(forSegment: 1), "History")
            XCTAssertEqual(selector.selectedSegment, 0, "Setup is selected on a fresh window")
            var tabs: [MainTab] = []
            controller.onMainTabChanged = { tabs.append($0) }

            controller.render(state)
            XCTAssertEqual(selector.selectedSegment, 0)
            XCTAssertFalse(try control("setup-scroll", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(try control("history-page", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(tabs.isEmpty, "render never dispatches a tab change")

            state.selectedMainTab = .history
            controller.render(state)
            XCTAssertEqual(selector.selectedSegment, 1)
            XCTAssertTrue(try control("setup-scroll", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertFalse(try control("history-page", in: controller).isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(tabs.isEmpty, "render never dispatches a tab change")

            selector.selectedSegment = 0
            XCTAssertTrue(selector.sendAction(selector.action, to: selector.target))
            XCTAssertEqual(tabs, [.setup])
            selector.selectedSegment = 1
            XCTAssertTrue(selector.sendAction(selector.action, to: selector.target))
            XCTAssertEqual(tabs, [.setup, .history])
            XCTAssertEqual(selector.segmentCount, 2, "the tab strip stays exactly two segments")
            XCTAssertFalse(controller.window?.isVisible ?? true)
        }
    }

    func testShortcutCardShowsDefaultAndSavedBinding() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let custom = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
            var state = makeState()
            controller.render(state)
            XCTAssertNotNil(view("shortcut-card", in: controller.window?.contentView))
            XCTAssertEqual(try text("shortcut-value", in: controller), "right Option")
            XCTAssertEqual(try button("shortcut-record", in: controller).title, "Record shortcut")
            XCTAssertEqual(try button("shortcut-reset", in: controller).title, "Reset to default")
            let subtitle: NSTextField = try control("setup-subtitle", in: controller)
            XCTAssertEqual(subtitle.stringValue, "Hold right Option to dictate. Release to transcribe and insert.")
            XCTAssertEqual(subtitle.accessibilityLabel(), "right Option dictation guidance")
            XCTAssertEqual(try control("ready-hint", in: controller).accessibilityLabel(),
                           "right Option dictation instruction")
            // R-007: the hotkey status appends the effective binding next to the backend.
            XCTAssertTrue(try text("hotkey-status", in: controller)
                .contains("backend: poll · binding: right Option"))

            state.setup.savedSettings(.success(AppConfig(provider: .openai, apiKey: "fixture-key",
                                                         dictationShortcut: .configured(custom))))
            controller.render(state)
            XCTAssertEqual(try text("shortcut-value", in: controller), "⇧⌘D")
            XCTAssertTrue(try text("hotkey-status", in: controller)
                .contains("backend: poll · binding: ⇧⌘D"))
            XCTAssertEqual(subtitle.stringValue, "Hold ⇧⌘D to dictate. Release to transcribe and insert.")
            XCTAssertEqual(subtitle.accessibilityLabel(), "⇧⌘D dictation guidance")
            XCTAssertEqual(try control("ready-hint", in: controller).accessibilityLabel(),
                           "⇧⌘D dictation instruction")

            // R-009(a): the .hotkey blocker status names the bound binding.
            state.isMonitoring = false
            state.monitoringIsPending = false
            controller.render(state)
            XCTAssertTrue(try text("hotkey-status", in: controller).contains("Hotkey unavailable for ⇧⌘D"))

            // R-009(c): an unreadable setting renders the advisory beside the control.
            var unreadable = makeState()
            unreadable.config = AppConfig(apiKey: "fixture-key")
            unreadable.setup.savedSettings(.success(AppConfig(apiKey: "fixture-key", dictationShortcut: .unreadable)))
            controller.render(unreadable)
            XCTAssertEqual(try text("shortcut-value", in: controller), "right Option")
            XCTAssertTrue(try text("shortcut-detail", in: controller)
                .contains("Saved shortcut couldn't be read; using right Option until you record a new one."))
        }
    }

    func testReservedWarningRendersBesideControl() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            let reserved = try XCTUnwrap(DictationShortcut.key(modifiers: [.command], keyCode: 49, keyLabel: nil))
            var state = makeState()
            state.setup.savedSettings(.success(AppConfig(provider: .openai, apiKey: "fixture-key",
                                                         dictationShortcut: .configured(reserved))))
            controller.render(state)
            XCTAssertEqual(try text("shortcut-value", in: controller), "⌘Space")
            let warning = try text("shortcut-detail", in: controller)
            XCTAssertTrue(warning.contains("macOS commonly uses this combination for Spotlight"))
            XCTAssertTrue(warning.contains("Echo will still use it"))
            XCTAssertTrue(warning.contains("change the shortcut if it doesn't reach Echo"))
            XCTAssertNotNil(view("shortcut-card", in: controller.window?.contentView))
        }
    }

    func testCaptureRecordingStateAndCancelRestore() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            controller.render(state)
            var captured: [DictationShortcut] = []
            var resets = 0
            var captureActive: [Bool] = []
            controller.onShortcutCaptured = { captured.append($0) }
            controller.onShortcutReset = { resets += 1 }
            controller.onShortcutCaptureActiveChanged = { captureActive.append($0) }
            let source = CaptureSourceFixture()
            controller.makeCaptureSource = { source }
            controller.heldModifierState = { ([], []) }

            try button("shortcut-record", in: controller).performClick(nil)
            XCTAssertEqual(source.startCount, 1)
            XCTAssertEqual(captureActive, [true], "recording activates the capture gate")
            XCTAssertEqual(try button("shortcut-record", in: controller).title, "Cancel")
            XCTAssertTrue(try text("shortcut-detail", in: controller)
                .contains("Press the combination you want to hold. Escape cancels."))
            let custom = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
            source.emit(ShortcutCaptureInput(kind: .keyDown, keyCode: 2,
                activeModifiers: [.shift, .command], charactersIgnoringModifiers: "d"))
            XCTAssertEqual(captured, [custom])
            XCTAssertEqual(source.stopCount, 1, "capture completion stops the source")
            XCTAssertEqual(captureActive, [true, false], "capture completion releases the gate")
            XCTAssertEqual(try button("shortcut-record", in: controller).title, "Record shortcut")
            XCTAssertFalse(try text("shortcut-detail", in: controller).contains("Press the combination"))

            // M1-005: a modifier held before capture starts seeds the draft; its release captures it.
            let seeded = CaptureSourceFixture()
            controller.makeCaptureSource = { seeded }
            controller.heldModifierState = { ([.optionRight], [.option]) }
            try button("shortcut-record", in: controller).performClick(nil)
            seeded.emit(ShortcutCaptureInput(kind: .flagsChanged, keyCode: 61,
                activeModifiers: [], charactersIgnoringModifiers: nil))
            XCTAssertEqual(captured.last, .rightOption, "a pre-held modifier is not misread as a press")
            XCTAssertEqual(seeded.stopCount, 1)
            XCTAssertEqual(captureActive, [true, false, true, false])

            let cancelled = CaptureSourceFixture()
            controller.makeCaptureSource = { cancelled }
            try button("shortcut-record", in: controller).performClick(nil)
            try button("shortcut-record", in: controller).performClick(nil)
            XCTAssertEqual(cancelled.stopCount, 1, "cancel stops the source")
            XCTAssertEqual(captured.count, 2, "cancel dispatches no captured binding")
            XCTAssertEqual(try button("shortcut-record", in: controller).title, "Record shortcut")
            XCTAssertEqual(captureActive, [true, false, true, false, true, false])

            let closing = CaptureSourceFixture()
            controller.makeCaptureSource = { closing }
            try button("shortcut-record", in: controller).performClick(nil)
            controller.window?.close()
            XCTAssertEqual(closing.stopCount, 1, "window close stops the source")
            XCTAssertEqual(captureActive, [true, false, true, false, true, false, true, false])

            let resetting = CaptureSourceFixture()
            controller.makeCaptureSource = { resetting }
            try button("shortcut-record", in: controller).performClick(nil)
            try button("shortcut-reset", in: controller).performClick(nil)
            XCTAssertEqual(resets, 1, "Reset to default dispatches the reset action")
            XCTAssertEqual(resetting.stopCount, 1, "reset stops an active capture")
            XCTAssertEqual(captureActive, [true, false, true, false, true, false, true, false, true, false])
        }
    }

    func testShortcutSaveFailureRendersBesideControl() async throws {
        try await MainActor.run {
            let controller = EchoWindowController()
            var state = makeState()
            state.dictationShortcutFailure = .writeFailed
            controller.render(state)
            XCTAssertTrue(try text("shortcut-detail", in: controller).contains("Couldn't save the shortcut"))
            XCTAssertEqual(try text("shortcut-value", in: controller), "right Option")
            state.dictationShortcutFailure = .invalidExistingConfig
            controller.render(state)
            XCTAssertTrue(try text("shortcut-detail", in: controller).contains("existing configuration is unreadable"))

            // SR4-N07: a failed capture start stays out of the recording state and reports a detail.
            let failed = CaptureSourceFixture()
            failed.startResult = false
            var captureActive: [Bool] = []
            controller.makeCaptureSource = { failed }
            controller.onShortcutCaptureActiveChanged = { captureActive.append($0) }
            controller.render(makeState())
            try button("shortcut-record", in: controller).performClick(nil)
            XCTAssertEqual(try button("shortcut-record", in: controller).title, "Record shortcut")
            XCTAssertTrue(try text("shortcut-detail", in: controller).contains("Couldn't start shortcut capture"))
            XCTAssertEqual(failed.stopCount, 1)
            XCTAssertFalse(captureActive.contains(true), "a failed start never activates the capture gate")
        }
    }
}

@MainActor
private func makeState(provider: TranscriptionProvider = .openai, connected: Bool = false) -> AppState {
    let config = AppConfig(provider: provider, apiKey: "fixture-key", geminiProject: "fixture-project")
    var state = AppState()
    state.config = config
    state.setup.savedSettings(.success(config))
    state.microphonePermission = .granted
    state.accessibilityTrusted = true
    state.postEventAccess = true
    state.inputMonitoringAccess = .granted
    state.isMonitoring = true
    state.hotkeyBackendDescription = "poll"
    if connected, let request = state.setup.beginTest() {
        state.setup.completeTest(request.identity, result: .success(ConnectionReceipt(
            provider: provider, model: config.selectedModel, testedAt: Date(timeIntervalSince1970: 1234))))
    }
    return state
}

@MainActor
private func descendants(_ view: NSView?) -> [NSView] {
    guard let view else { return [] }
    return [view] + view.subviews.flatMap { descendants($0) }
}

@MainActor
private func view(_ id: String, in root: NSView?) -> NSView? {
    descendants(root).first { $0.identifier?.rawValue == id }
}

@MainActor
private func control<T: NSView>(_ id: String, in controller: EchoWindowController) throws -> T {
    try XCTUnwrap(view(id, in: controller.window?.contentView) as? T, "Missing actual native control: \(id)")
}

@MainActor
private func button(_ id: String, in controller: EchoWindowController) throws -> NSButton {
    try control(id, in: controller)
}

@MainActor
private func text(_ id: String, in controller: EchoWindowController) throws -> String {
    let field: NSTextField = try control(id, in: controller)
    return field.stringValue
}

@MainActor
private final class CaptureSourceFixture: ShortcutCaptureSource {
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var startResult = true
    private var handler: ((ShortcutCaptureInput) -> Void)?

    func start(onEvent: @escaping (ShortcutCaptureInput) -> Void) -> Bool {
        startCount += 1
        guard startResult else { return false }
        handler = onEvent
        return true
    }

    func stop() {
        stopCount += 1
        handler = nil
    }

    func emit(_ input: ShortcutCaptureInput) { handler?(input) }
}

private final class ViewActionLedger: Sendable {
    struct State {
        var actions: [String] = []
        var starts = 0
        var outputs = 0
        var time: TimeInterval = 10
        var phases: [DictationPhase] = []
    }
    let lock = OSAllocatedUnfairLock(initialState: State())
    func record(_ action: String) { lock.withLock { $0.actions.append(action) } }
    func snapshot() -> State { lock.withLock { $0 } }
}
