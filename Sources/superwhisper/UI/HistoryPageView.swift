import AppKit

/// History tab content. It renders a `HistoryProjection` without any I/O: it never touches the
/// store, the file system or the pasteboard. Copy and Clear dispatch typed callbacks only.
@MainActor
final class HistoryPageView: NSView {
    var onCopy: ((TranscriptionHistoryEntry) -> Void)?
    var onClear: (() -> Void)?

    private let countLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(wrappingLabelWithString: "")
    private let emptyLabel = NSTextField(wrappingLabelWithString: "No transcriptions yet. Hold your dictation shortcut to dictate; transcripts appear here.")
    private let unreadableLabel = NSTextField(wrappingLabelWithString: "")
    private let scroll = NSScrollView()
    private let document = HistoryDocumentView()
    private let tilesStack = NSStackView()
    private lazy var clearButton: NSButton = {
        let control = NSButton(title: "Clear", target: self, action: #selector(clearPressed))
        control.bezelStyle = .rounded
        identify(control, "history-clear", "Clear history")
        return control
    }()
    private var tileSignature: [UUID] = []
    private var entryByButton: [ObjectIdentifier: TranscriptionHistoryEntry] = [:]

    init() {
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func render(_ projection: HistoryProjection) {
        countLabel.stringValue = "\(projection.entries.count) of \(projection.cap) entries"
        countLabel.isHidden = projection.condition == .unreadable
        clearButton.isEnabled = projection.condition == .readable && !projection.entries.isEmpty
        let status = projection.statusText ?? ""
        statusLabel.stringValue = status
        statusLabel.isHidden = status.isEmpty

        let isUnreadable = projection.condition == .unreadable
        unreadableLabel.isHidden = !isUnreadable
        unreadableLabel.stringValue = isUnreadable
            ? "History file is unreadable at \(projection.fileURL.path). Echo will not overwrite it; move it aside to recover."
            : ""
        emptyLabel.isHidden = isUnreadable || !projection.entries.isEmpty
        tilesStack.isHidden = isUnreadable || projection.entries.isEmpty

        let signature = projection.entries.map(\.id)
        guard signature != tileSignature else { return }
        rebuildTiles(projection.entries)
        tileSignature = signature
    }

    private func setupUI() {
        identify(self, "history-page", "History")

        countLabel.font = .systemFont(ofSize: 13, weight: .medium)
        countLabel.textColor = .secondaryLabelColor
        identify(countLabel, "history-count", "History entry count")
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.maximumNumberOfLines = 0
        statusLabel.lineBreakMode = .byWordWrapping
        identify(statusLabel, "history-status", "History status")
        statusLabel.isHidden = true
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.maximumNumberOfLines = 0
        emptyLabel.lineBreakMode = .byWordWrapping
        identify(emptyLabel, "history-empty", "Empty history")
        emptyLabel.isHidden = true
        unreadableLabel.textColor = .systemOrange
        unreadableLabel.maximumNumberOfLines = 0
        unreadableLabel.lineBreakMode = .byWordWrapping
        identify(unreadableLabel, "history-unreadable", "Unreadable history file")
        unreadableLabel.isHidden = true

        let countRow = NSStackView(views: [countLabel, spacer(), clearButton])
        countRow.orientation = .horizontal
        countRow.alignment = .centerY
        countRow.spacing = 10
        let header = NSStackView(views: [countRow, statusLabel])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 8
        for view in [countRow, statusLabel] {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.widthAnchor.constraint(equalTo: header.widthAnchor).isActive = true
        }
        header.translatesAutoresizingMaskIntoConstraints = false
        addSubview(header)

        scroll.identifier = NSUserInterfaceItemIdentifier("history-scroll")
        scroll.setAccessibilityLabel("History entries")
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)

        tilesStack.orientation = .vertical
        tilesStack.alignment = .leading
        tilesStack.spacing = 12

        let column = NSStackView(views: [unreadableLabel, emptyLabel, tilesStack])
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = 12
        for view in [unreadableLabel, emptyLabel, tilesStack] {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        }
        column.translatesAutoresizingMaskIntoConstraints = false
        document.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(column)
        scroll.documentView = document
        document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            column.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            column.topAnchor.constraint(equalTo: document.topAnchor),
            column.bottomAnchor.constraint(equalTo: document.bottomAnchor),
        ])
    }

    private func rebuildTiles(_ entries: [TranscriptionHistoryEntry]) {
        for view in tilesStack.arrangedSubviews {
            tilesStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        entryByButton.removeAll()
        for entry in entries {
            let tile = makeTile(entry)
            tile.translatesAutoresizingMaskIntoConstraints = false
            tilesStack.addArrangedSubview(tile)
            tile.widthAnchor.constraint(equalTo: tilesStack.widthAnchor).isActive = true
        }
    }

    private func makeTile(_ entry: TranscriptionHistoryEntry) -> NSView {
        let id = entry.id.uuidString
        let timeLabel = NSTextField(labelWithString: entry.recordedAt.formatted(date: .abbreviated, time: .shortened))
        timeLabel.font = .systemFont(ofSize: 12)
        timeLabel.textColor = .secondaryLabelColor
        identify(timeLabel, "history-time-\(id)", "Recorded time")
        let copyButton = NSButton(title: "Copy", target: self, action: #selector(copyPressed(_:)))
        copyButton.bezelStyle = .rounded
        copyButton.controlSize = .small
        identify(copyButton, "history-copy-\(id)", "Copy transcript")
        entryByButton[ObjectIdentifier(copyButton)] = entry
        let textLabel = NSTextField(wrappingLabelWithString: entry.text)
        textLabel.isEditable = false
        textLabel.isSelectable = false
        textLabel.maximumNumberOfLines = 0
        textLabel.lineBreakMode = .byWordWrapping
        textLabel.preferredMaxLayoutWidth = 520
        textLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        identify(textLabel, "history-text-\(id)", "Transcript text")

        let row = NSStackView(views: [timeLabel, spacer(), copyButton])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        let stack = NSStackView(views: [row, textLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        for view in [row, textLabel] {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        let tile = NSView()
        identify(tile, "history-tile-\(id)", "History entry")
        tile.wantsLayer = true
        tile.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        tile.layer?.cornerRadius = 10
        tile.layer?.borderWidth = 1
        tile.layer?.borderColor = NSColor.separatorColor.cgColor
        stack.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: tile.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -12),
        ])
        return tile
    }

    @objc private func copyPressed(_ sender: NSButton) {
        guard let entry = entryByButton[ObjectIdentifier(sender)] else { return }
        onCopy?(entry)
    }

    @objc private func clearPressed() { onClear?() }

    private func identify(_ view: NSView, _ id: String, _ name: String) {
        view.identifier = NSUserInterfaceItemIdentifier(id)
        view.setAccessibilityLabel(name)
    }

    private func spacer() -> NSView {
        let view = NSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }
}

private final class HistoryDocumentView: NSView {
    override var isFlipped: Bool { true }
}
