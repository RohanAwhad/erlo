import AVFoundation
import Foundation
import XCTest

@testable import Echo

/// Env-gated live tests: each one makes **paid** Vertex calls billed to the project in
/// the live config, so all three are skipped unless `ECHO_LIVE_SPEAK=1` is set
/// explicitly. They never run as part of a plain `swift test`.
///
/// Environment: `ECHO_LIVE_SPEAK`, `ECHO_LIVE_SPEAK_SHORT` (the `SD-007`/`ASM-S1` probe),
/// `ECHO_LIVE_SPEAK_PROJECT` / `ECHO_LIVE_SPEAK_LOCATION` (default: the config's values,
/// so the probe exercises what the product uses), `ECHO_LIVE_SPEAK_OUT` (audition WAV
/// path). Project/location/model ids, durations and byte counts are printed; token or
/// credential values never are.
final class SpeakWithEchoLiveTests: XCTestCase {
    /// Long enough to be worth compressing, short enough to keep one TTS call cheap.
    private static let fixture = """
    Echo began as a hold-to-talk dictation tool for macOS: hold the right Option key, speak, release, and the
    transcript is typed at the cursor of whatever application is frontmost. It supports two providers, OpenAI
    and Gemini on Vertex AI, and the choice is persisted in a small JSON config beside the app's application
    support directory. Credentials come either from an API key pasted into the window or from Google
    Application Default Credentials minted in-process, and first launch seeds whatever it can from the user's
    shell profiles so the tool is usable without hand-editing JSON. The dictation path is deliberately narrow:
    a global modifier monitor starts and stops an AVAudioRecorder, the audio is posted to the selected
    provider, and the returned text is inserted with synthetic Unicode key events, falling back to the
    clipboard when the target application refuses posted events. Around that core sit diagnostics that report
    the state of every macOS permission the tool depends on, an installer that builds and signs a real app
    bundle, and a release script that produces a distributable disk image.
    """

    func testLiveSummaryCallReturnsASummary() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ECHO_LIVE_SPEAK"] == "1")

        let target = try Self.liveTarget()
        let start = Date()
        let result = await target.summarizer.summarize(Self.fixture)
        let elapsed = Date().timeIntervalSince(start)

        let summary = try XCTUnwrap(try? result.get(), "summary call failed: \(result)")
        XCTAssertFalse(summary.isEmpty)
        XCTAssertLessThan(
            summary.count,
            Self.fixture.count,
            "the summary must be shorter than the input"
        )

        EchoLogger.log(
            "speak_live_summary project=\(target.project) location=\(target.location) "
                + "model=\(VertexTextSummarizer.model) chars_in=\(Self.fixture.count) chars_out=\(summary.count) "
                + "seconds=\(String(format: "%.2f", elapsed))"
        )
        print("live summary: chars_in=\(Self.fixture.count) chars_out=\(summary.count) seconds=\(elapsed)")
    }

    func testLiveSynthesisReturnsPlayableWav() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ECHO_LIVE_SPEAK"] == "1")

        let target = try Self.liveTarget()
        let summaryResult = await target.summarizer.summarize(Self.fixture)
        let summary = try XCTUnwrap(try? summaryResult.get(), "summary call failed: \(summaryResult)")

        let start = Date()
        let audioResult = await target.synthesizer.synthesize(summary)
        let elapsed = Date().timeIntervalSince(start)

        let audio = try XCTUnwrap(try? audioResult.get(), "synthesis call failed: \(audioResult)")
        XCTAssertFalse(audio.isEmpty)

        let player = try AVAudioPlayer(data: audio)
        XCTAssertGreaterThan(player.duration, 0, "the returned WAV must have a playable duration")

        let environment = ProcessInfo.processInfo.environment
        let outputPath = environment["ECHO_LIVE_SPEAK_OUT"]
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("echo-speak-live-\(UUID().uuidString).wav").path
        let outputURL = URL(fileURLWithPath: outputPath)
        try audio.write(to: outputURL)

        EchoLogger.log(
            "speak_live_synthesis project=\(target.project) location=\(target.location) "
                + "model=\(VertexSpeechSynthesizer.model) voice=\(VertexSpeechSynthesizer.voiceName) "
                + "bytes=\(audio.count) duration=\(String(format: "%.2f", player.duration)) "
                + "seconds=\(String(format: "%.2f", elapsed))"
        )
        print("live synthesis: bytes=\(audio.count) duration=\(player.duration) wav=\(outputURL.path)")
    }

    func testLiveShortSelectionIsNotRefused() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ECHO_LIVE_SPEAK"] == "1")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ECHO_LIVE_SPEAK_SHORT"] == "1")

        let target = try Self.liveTarget()
        let short = "Echo reads a short selection aloud without refusing it."
        let result = await target.summarizer.summarize(short)
        let summary = try XCTUnwrap(try? result.get(), "summary call failed: \(result)")

        // The substantive claim stays a live observation: the wording is not promised, so
        // this only checks that the text came back rather than a refusal or a meta-reply.
        XCTAssertFalse(summary.isEmpty, "a short selection must not be refused")
        XCTAssertFalse(summary.lowercased().contains("too short"), "refusal: \(summary)")
        XCTAssertFalse(summary.lowercased().contains("cannot summarize"), "refusal: \(summary)")

        EchoLogger.log(
            "speak_live_short project=\(target.project) location=\(target.location) "
                + "chars_in=\(short.count) chars_out=\(summary.count)"
        )
        print("live short selection: chars_in=\(short.count) chars_out=\(summary.count) text=\(summary)")
    }

    private struct LiveTarget {
        let project: String
        let location: String
        let summarizer: VertexTextSummarizer
        let synthesizer: VertexSpeechSynthesizer
    }

    /// Reads the human's config read-only and wires the two clients exactly as the
    /// product does, so the probe exercises the persisted project and location.
    private static func liveTarget() throws -> LiveTarget {
        let config = try XCTUnwrap(AppConfig.loadForDisplay(), "no readable config")
        let environment = ProcessInfo.processInfo.environment
        let project = environment["ECHO_LIVE_SPEAK_PROJECT"] ?? config.geminiProject
        let location = environment["ECHO_LIVE_SPEAK_LOCATION"] ?? config.geminiLocation

        XCTAssertFalse(project.isEmpty, "gemini_project is empty; nothing to call")

        let auth = VertexTokenProvider()
        let session = URLSession.shared

        return LiveTarget(
            project: project,
            location: location,
            summarizer: VertexTextSummarizer(
                project: project,
                location: location,
                tokenProvider: { try await auth.accessToken() },
                dataLoader: { request in try await session.data(for: request) }
            ),
            synthesizer: VertexSpeechSynthesizer(
                project: project,
                location: location,
                tokenProvider: { try await auth.accessToken() },
                dataLoader: { request in try await session.data(for: request) }
            )
        )
    }
}
