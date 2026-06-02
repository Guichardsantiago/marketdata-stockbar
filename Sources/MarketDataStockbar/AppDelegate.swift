import AppKit
import TouchBarPrivate

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate {
    private let trayIdentifier = NSTouchBarItem.Identifier("app.marketdata.touchbar.ticker.tray")
    private let tickerIdentifier = NSTouchBarItem.Identifier("app.marketdata.touchbar.ticker.view")

    private var config = Config.load()
    private var client = PricesClient(token: nil)

    private var statusItem: NSStatusItem!
    private var symbolsMenuItem: NSMenuItem?
    private var tickerView: TickerView!
    private var modalBar: NSTouchBar!
    private var timer: Timer?
    private var presented = false
    private var preferences: PreferencesWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupTouchBar()
        showTicker()
        applyConfig(initial: true)
    }

    /// (Re)build everything that depends on config values, then refresh data.
    /// Called at launch and whenever settings are saved.
    private func applyConfig(initial: Bool = false) {
        client = PricesClient(token: config.token)
        tickerView.pointsPerSecond = CGFloat(config.scrollPointsPerSecond)
        symbolsMenuItem?.title = "Symbols: \(config.symbols.joined(separator: ", "))"

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: config.refreshSeconds, repeats: true) { [weak self] _ in
            self?.refresh()
        }

        if initial {
            renderMessage("Loading \(config.symbols.joined(separator: ", "))…")
        }
        refresh()
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "📈"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show / Hide Ticker", action: #selector(toggleTicker), keyEquivalent: "t"))
        menu.addItem(NSMenuItem(title: "Refresh Now", action: #selector(refresh), keyEquivalent: "r"))
        menu.addItem(.separator())
        let symbolsItem = NSMenuItem(title: "Symbols: \(config.symbols.joined(separator: ", "))", action: nil, keyEquivalent: "")
        symbolsItem.isEnabled = false
        menu.addItem(symbolsItem)
        symbolsMenuItem = symbolsItem
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openPreferences), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    @objc private func openPreferences() {
        // Recreate each time so the window reflects the current config.
        let controller = PreferencesWindowController(config: config) { [weak self] updated in
            guard let self else { return }
            self.config = updated
            self.config.save()
            self.applyConfig()
        }
        preferences = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Touch Bar

    private func setupTouchBar() {
        TBPrivate.setShowsCloseBoxWhenFrontMost(false)

        // A small button that lives permanently in the Control Strip.
        let tray = NSCustomTouchBarItem(identifier: trayIdentifier)
        let button = NSButton(title: "📈", target: self, action: #selector(toggleTicker))
        button.bezelStyle = .rounded
        tray.view = button
        TBPrivate.addSystemTrayItem(tray)
        TBPrivate.setControlStripPresence(for: trayIdentifier, display: true)

        // The wide, scrolling tape shown when the Touch Bar is presented.
        tickerView = TickerView(frame: NSRect(x: 0, y: 0, width: 1004, height: 30))
        tickerView.pointsPerSecond = CGFloat(config.scrollPointsPerSecond)

        modalBar = NSTouchBar()
        modalBar.delegate = self
        modalBar.defaultItemIdentifiers = [tickerIdentifier]
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == tickerIdentifier else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = tickerView
        return item
    }

    @objc private func toggleTicker() {
        presented ? hideTicker() : showTicker()
    }

    private func showTicker() {
        TBPrivate.presentSystemModal(modalBar, identifier: trayIdentifier)
        presented = true
        // The system close (✕) button is created along with the presented bar,
        // so hide it once its view tree exists.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            TBPrivate.hideCloseButton()
        }
    }

    private func hideTicker() {
        TBPrivate.dismissSystemModal(modalBar)
        presented = false
    }

    // MARK: - Data

    @objc private func refresh() {
        client.fetch(symbols: config.symbols) { [weak self] result in
            guard let self else { return }
            DispatchQueue.main.async {
                switch result {
                case .success(let quotes) where !quotes.isEmpty:
                    self.render(quotes)
                case .success:
                    self.renderMessage("No data for \(self.config.symbols.joined(separator: ", "))")
                case .failure(let error):
                    self.renderMessage("Market Data error: \(error.localizedDescription)")
                }
            }
        }
    }

    private func render(_ quotes: [String: Quote]) {
        let line = NSMutableAttributedString()
        let font = NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        let neutral = NSColor(white: 0.85, alpha: 1)
        let dim = NSColor(white: 0.45, alpha: 1)

        for symbol in config.symbols {
            guard let quote = quotes[symbol] else { continue }

            // Color and arrow reflect the daily change vs. the previous close.
            let color: NSColor
            let arrow: String
            if quote.change > 0 { color = .systemGreen; arrow = "▲" }
            else if quote.change < 0 { color = .systemRed; arrow = "▼" }
            else { color = neutral; arrow = "" }

            let pct = quote.changePct * 100   // API returns a fraction (0.0016 = 0.16%)
            let detail = String(format: "%@ %@%.2f (%+.2f%%)", arrow, quote.change >= 0 ? "+" : "", quote.change, pct)

            line.append(NSAttributedString(string: "\(symbol) ",
                                           attributes: [.foregroundColor: NSColor.white, .font: font]))
            line.append(NSAttributedString(string: format(quote.price),
                                           attributes: [.foregroundColor: neutral, .font: font]))
            line.append(NSAttributedString(string: " \(detail)",
                                           attributes: [.foregroundColor: color, .font: font]))
            line.append(NSAttributedString(string: "    •    ",
                                           attributes: [.foregroundColor: dim, .font: font]))
        }

        tickerView.update(attributed: line)
    }

    private func renderMessage(_ text: String) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor(white: 0.85, alpha: 1),
            .font: font,
        ]
        tickerView.update(attributed: NSAttributedString(string: text + "        ", attributes: attributes))
    }

    private func format(_ price: Double) -> String {
        String(format: "%.2f", price)
    }
}
