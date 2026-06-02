import Foundation

/// User configuration, loaded from ~/.config/marketdata-stockbar/config.json
/// (migrated from the former ~/.config/marketticker/ path on first launch).
/// A starter file is written on first launch. The MARKETDATA_TOKEN environment
/// variable, if set, overrides the token in the file.
struct Config {
    var token: String?
    var symbols: [String]
    var refreshSeconds: Double
    var scrollPointsPerSecond: Double

    static let fileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/marketdata-stockbar/config.json")

    /// Pre-rename location, migrated on first launch so existing settings carry over.
    private static let legacyFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/marketticker/config.json")

    static func load() -> Config {
        var config = Config(
            token: nil,
            symbols: ["AAPL", "MSFT", "GOOGL", "AMZN", "NVDA", "TSLA", "SPY"],
            refreshSeconds: 60,
            scrollPointsPerSecond: 40
        )

        let fm = FileManager.default

        // Migrate config from the old app name if present and not yet migrated.
        if !fm.fileExists(atPath: fileURL.path), fm.fileExists(atPath: legacyFileURL.path) {
            try? fm.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.copyItem(at: legacyFileURL, to: fileURL)
        }

        if let data = try? Data(contentsOf: fileURL),
           let parsed = try? JSONDecoder().decode(RawConfig.self, from: data) {
            if let t = parsed.token, !t.isEmpty { config.token = t }
            if let s = parsed.symbols, !s.isEmpty { config.symbols = s }
            if let r = parsed.refreshSeconds { config.refreshSeconds = max(1, r) }
            if let p = parsed.scrollPointsPerSecond { config.scrollPointsPerSecond = max(5, p) }
        } else {
            // First run: drop a starter config so there is something to edit.
            try? fm.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let starter = RawConfig(
                token: "",
                symbols: config.symbols,
                refreshSeconds: config.refreshSeconds,
                scrollPointsPerSecond: config.scrollPointsPerSecond
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted]
            if let data = try? encoder.encode(starter) {
                try? data.write(to: fileURL)
            }
        }

        if let env = ProcessInfo.processInfo.environment["MARKETDATA_TOKEN"], !env.isEmpty {
            config.token = env
        }
        return config
    }

    /// Persist the current values back to the config file (pretty-printed JSON).
    func save() {
        let raw = RawConfig(
            token: token ?? "",
            symbols: symbols,
            refreshSeconds: refreshSeconds,
            scrollPointsPerSecond: scrollPointsPerSecond
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(raw) else { return }
        try? FileManager.default.createDirectory(
            at: Config.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: Config.fileURL)
    }
}

private struct RawConfig: Codable {
    var token: String?
    var symbols: [String]?
    var refreshSeconds: Double?
    var scrollPointsPerSecond: Double?
}
