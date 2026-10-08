import AVFoundation
import Observation
import SwiftUI

/// A keyboard extension cannot record and cannot present a permission prompt,
/// so the containing app is what holds the microphone grant.
@MainActor
@Observable
final class MicPermissionModel {
    var status: String = "checking…"

    func refresh() {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: status = "granted"
        case .denied: status = "denied"
        case .undetermined: status = "undetermined"
        @unknown default: status = "unknown"
        }
    }

    func request() {
        AVAudioApplication.requestRecordPermission { granted in
            Task { @MainActor in
                self.status = granted ? "granted" : "denied"
            }
        }
    }
}

struct ContentView: View {
    @State private var mic = MicPermissionModel()
    @Environment(\.scenePhase) private var scenePhase

    private var recorder: RecordingService { RecordingService.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("mic: \(mic.status)")
                .font(.system(.caption, design: .monospaced))

            HStack(spacing: 12) {
                if recorder.isRecording {
                    Text(String(format: "%.1f s   peak %.0f dB", recorder.elapsed, recorder.peak))
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(recorder.status)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button(recorder.isRecording ? "Done" : "Record") {
                    if recorder.isRecording {
                        Task { await recorder.stopAndTranscribe() }
                    } else {
                        recorder.start()
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(mic.status != "granted")
            }

            Divider()

            HStack {
                Text("transcript").font(.subheadline.bold())
                Spacer()
                Button("Copy") { UIPasteboard.general.string = recorder.transcript }
                    .font(.footnote)
                    .disabled(recorder.transcript.isEmpty)
            }

            ScrollView {
                Text(recorder.transcript.isEmpty ? "—" : recorder.transcript)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: .infinity)
        }
        .padding()
        .onAppear {
            mic.refresh()
            recorder.refreshTranscript()
            startIfPending()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { startIfPending() }
        }
        .onChange(of: recorder.pendingAutoStart) { _, pending in
            // A cold launch from the URL can deliver `echo://record` after
            // onAppear has already run, so watch the flag too.
            if pending { startIfPending() }
        }
    }

    /// Only fires once the scene is foreground — activating the audio session
    /// any earlier is refused.
    private func startIfPending() {
        guard recorder.pendingAutoStart, !recorder.isRecording else { return }
        recorder.pendingAutoStart = false
        recorder.start()
    }
}
