import UIKit

/// The insertion half of the flow, and the trigger.
///
/// iOS gives a keyboard extension no microphone at all — "No access to
/// microphone and speaker" survives Full Access (see devlogs) — so the mic key
/// here opens the containing app instead, which is where capture has to start.
/// That is the same shape Wispr Flow and other dictation keyboards use.
///
/// Stopping needs no microphone, so the keyboard can ask for it by dropping a
/// file in the shared App Group container.
final class KeyboardViewController: UIInputViewController {
    private static let groupID = "group.com.rohanawhad.erlo"
    private static let transcriptFileName = "transcript.txt"
    private static let stopRequestFileName = "stop-request.txt"

    private let statusLabel = UILabel()
    private let micButton = UIButton(type: .system)
    private let stopButton = UIButton(type: .system)
    private let insertButton = UIButton(type: .system)
    private let globeButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground

        statusLabel.numberOfLines = 0
        statusLabel.font = .monospacedSystemFont(ofSize: 11, weight: .regular)

        micButton.setTitle("● dictate", for: .normal)
        micButton.addTarget(self, action: #selector(micPressed), for: .touchUpInside)

        stopButton.setTitle("✓ stop", for: .normal)
        stopButton.addTarget(self, action: #selector(stopPressed), for: .touchUpInside)

        insertButton.setTitle("insert", for: .normal)
        insertButton.addTarget(self, action: #selector(insertPressed), for: .touchUpInside)

        globeButton.setTitle("🌐", for: .normal)
        globeButton.addTarget(self, action: #selector(globePressed), for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [micButton, stopButton])
        let bottomRow = UIStackView(arrangedSubviews: [insertButton, globeButton])
        for row in [topRow, bottomRow] {
            row.axis = .horizontal
            row.spacing = 12
            row.distribution = .fillEqually
        }

        let stack = UIStackView(arrangedSubviews: [statusLabel, topRow, bottomRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            view.heightAnchor.constraint(equalToConstant: 220),
        ])

        refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    @objc private func globePressed() {
        advanceToNextInputMode()
    }

    @objc private func micPressed() {
        guard hasFullAccess else {
            statusLabel.text = "Turn on Allow Full Access\nfor the Erlo keyboard in Settings."
            return
        }

        guard let url = URL(string: "erlo://record") else { return }

        statusLabel.text = "opening Erlo…"

        // `extensionContext.open` returns false for keyboards on iOS 26 (the
        // system logs `_LSIsRequestAllowed`), so walk the responder chain to the
        // UIApplication instance instead. This is the call that works with Full
        // Access — see SO 79850209 and KeyboardKit issue 968. The app is opened
        // only to let it activate the microphone session; recording continues in
        // its process once you swipe back.
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:]) { [weak self] opened in
                    Task { @MainActor in
                        self?.statusLabel.text = opened
                            ? Self.recordingHint
                            : "iOS refused to open Erlo."
                    }
                }
                return
            }
            responder = current.next
        }

        extensionContext?.open(url) { [weak self] opened in
            Task { @MainActor in
                self?.statusLabel.text = opened
                    ? Self.recordingHint
                    : "No UIApplication reachable;\nErlo could not be opened."
            }
        }
    }

    private static let recordingHint = """
        Erlo is recording.
        Swipe back (top-left) and talk.
        Tap ✓ stop when done.
        """

    @objc private func stopPressed() {
        guard let url = sharedURL(Self.stopRequestFileName) else {
            statusLabel.text = "no shared container"
            return
        }
        try? "stop".write(to: url, atomically: true, encoding: .utf8)
        statusLabel.text = "stop requested.\nTap insert once it lands."
    }

    @objc private func insertPressed() {
        guard let text = sharedTranscript(), !text.isEmpty else {
            statusLabel.text = "nothing to insert yet"
            return
        }
        textDocumentProxy.insertText(text)
        statusLabel.text = "inserted \(text.count) chars"
    }

    private func sharedURL(_ name: String) -> URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: Self.groupID)?
            .appendingPathComponent(name)
    }

    private func sharedTranscript() -> String? {
        guard let url = sharedURL(Self.transcriptFileName) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    private func refresh() {
        guard hasFullAccess else {
            statusLabel.text = "Turn on Allow Full Access\nfor the Erlo keyboard in Settings."
            return
        }

        guard let text = sharedTranscript(), !text.isEmpty else {
            statusLabel.text = "no transcript yet —\ntap ● dictate"
            return
        }

        let preview = text.count > 90 ? String(text.prefix(90)) + "…" : text
        statusLabel.text = "ready (\(text.count) chars)\n\(preview)"
    }
}
