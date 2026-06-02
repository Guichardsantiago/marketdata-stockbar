import AppKit

/// A small settings window: manage the ticker symbols (add / remove) and edit
/// the API token, refresh interval, and scroll speed. Saving hands a fresh
/// `Config` back to the caller, which persists and applies it live.
final class PreferencesWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private let baseConfig: Config
    private let onSave: (Config) -> Void

    private var symbols: [String]
    private let tableView = NSTableView()
    private let symbolField = NSTextField()
    private let tokenField = NSTextField()
    private let refreshField = NSTextField()
    private let speedField = NSTextField()
    private let removeButton = NSButton()

    init(config: Config, onSave: @escaping (Config) -> Void) {
        self.baseConfig = config
        self.symbols = config.symbols
        self.onSave = onSave

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 480),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.title = "MarketData Stockbar Settings"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        buildUI()
        refreshButtonState()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Layout

    private func buildUI() {
        guard let content = window?.contentView else { return }

        content.addSubview(makeLabel("Tickers", frame: NSRect(x: 20, y: 446, width: 200, height: 18), bold: true))

        // Symbols table inside a scroll view.
        let scroll = NSScrollView(frame: NSRect(x: 20, y: 276, width: 400, height: 162))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.autohidesScrollers = true

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("symbol"))
        column.width = 380
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.rowHeight = 22
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(removeSelected)
        scroll.documentView = tableView
        content.addSubview(scroll)

        // Add a symbol.
        symbolField.frame = NSRect(x: 20, y: 244, width: 320, height: 24)
        symbolField.placeholderString = "Add symbol, e.g. AAPL"
        symbolField.target = self
        symbolField.action = #selector(addSymbol)
        content.addSubview(symbolField)

        let addButton = NSButton(title: "+", target: self, action: #selector(addSymbol))
        addButton.bezelStyle = .rounded
        addButton.frame = NSRect(x: 348, y: 242, width: 30, height: 28)
        content.addSubview(addButton)

        removeButton.title = "−"
        removeButton.bezelStyle = .rounded
        removeButton.target = self
        removeButton.action = #selector(removeSelected)
        removeButton.frame = NSRect(x: 382, y: 242, width: 30, height: 28)
        content.addSubview(removeButton)

        // API token.
        content.addSubview(makeLabel("API token", frame: NSRect(x: 20, y: 204, width: 200, height: 18), bold: true))
        tokenField.frame = NSRect(x: 20, y: 178, width: 400, height: 24)
        tokenField.placeholderString = "Market Data token (blank = AAPL only)"
        tokenField.stringValue = baseConfig.token ?? ""
        content.addSubview(tokenField)

        // Refresh interval.
        content.addSubview(makeLabel("Refresh (seconds)", frame: NSRect(x: 20, y: 146, width: 180, height: 18), bold: true))
        refreshField.frame = NSRect(x: 20, y: 120, width: 120, height: 24)
        refreshField.stringValue = trimmedNumber(baseConfig.refreshSeconds)
        content.addSubview(refreshField)

        // Scroll speed.
        content.addSubview(makeLabel("Scroll speed (pts/sec)", frame: NSRect(x: 220, y: 146, width: 200, height: 18), bold: true))
        speedField.frame = NSRect(x: 220, y: 120, width: 120, height: 24)
        speedField.stringValue = trimmedNumber(baseConfig.scrollPointsPerSecond)
        content.addSubview(speedField)

        // Save / Cancel.
        let save = NSButton(title: "Save", target: self, action: #selector(saveAndClose))
        save.bezelStyle = .rounded
        save.keyEquivalent = "\r"
        save.frame = NSRect(x: 340, y: 20, width: 80, height: 32)
        content.addSubview(save)

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancel.bezelStyle = .rounded
        cancel.keyEquivalent = "\u{1b}"
        cancel.frame = NSRect(x: 252, y: 20, width: 80, height: 32)
        content.addSubview(cancel)
    }

    private func makeLabel(_ text: String, frame: NSRect, bold: Bool) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.frame = frame
        if bold { label.font = .boldSystemFont(ofSize: NSFont.systemFontSize) }
        return label
    }

    private func trimmedNumber(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    // MARK: - Actions

    @objc private func addSymbol() {
        let entry = symbolField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !entry.isEmpty, !symbols.contains(entry) else {
            symbolField.stringValue = ""
            return
        }
        symbols.append(entry)
        symbolField.stringValue = ""
        tableView.reloadData()
        tableView.scrollRowToVisible(symbols.count - 1)
        refreshButtonState()
    }

    @objc private func removeSelected() {
        let row = tableView.selectedRow
        guard symbols.indices.contains(row) else { return }
        symbols.remove(at: row)
        tableView.reloadData()
        refreshButtonState()
    }

    @objc private func saveAndClose() {
        var updated = baseConfig
        updated.symbols = symbols
        let token = tokenField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.token = token.isEmpty ? nil : token
        updated.refreshSeconds = max(1, Double(refreshField.stringValue) ?? baseConfig.refreshSeconds)
        updated.scrollPointsPerSecond = max(5, Double(speedField.stringValue) ?? baseConfig.scrollPointsPerSecond)
        onSave(updated)
        window?.close()
    }

    @objc private func cancel() {
        window?.close()
    }

    private func refreshButtonState() {
        removeButton.isEnabled = tableView.selectedRow >= 0 && !symbols.isEmpty
    }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int { symbols.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("cell")
        let cell = (tableView.makeView(withIdentifier: identifier, owner: self) as? NSTextField) ?? {
            let field = NSTextField(labelWithString: "")
            field.identifier = identifier
            field.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            return field
        }()
        cell.stringValue = symbols[row]
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        refreshButtonState()
    }
}
