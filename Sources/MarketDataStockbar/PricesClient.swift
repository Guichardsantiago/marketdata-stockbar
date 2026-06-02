import Foundation

/// A single symbol's real-time snapshot.
struct Quote {
    let price: Double        // SmartMid (falls back to last)
    let change: Double       // currency change vs. previous close
    let changePct: Double    // fractional change vs. previous close (0.0016 = 0.16%)
}

/// Calls the Market Data real-time prices endpoint:
///   GET https://api.marketdata.app/v1/stocks/prices/?symbols=AAPL,MSFT,...
/// and returns a [symbol: Quote] map (mid price + daily change vs. previous close).
struct PricesClient {
    let token: String?

    private let base = URL(string: "https://api.marketdata.app/v1/stocks/prices/")!

    func fetch(symbols: [String], completion: @escaping (Result<[String: Quote], Error>) -> Void) {
        guard !symbols.isEmpty else {
            completion(.success([:]))
            return
        }

        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "symbols", value: symbols.joined(separator: ","))]

        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 15
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        URLSession.shared.dataTask(with: request) { data, _, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let data else {
                completion(.failure(TickerError.noData))
                return
            }
            do {
                let decoded = try JSONDecoder().decode(PricesResponse.self, from: data)
                guard decoded.s == "ok", let symbols = decoded.symbol else {
                    // "no_data" / "error" responses come back with s != "ok".
                    completion(.success([:]))
                    return
                }
                // prices endpoint returns `mid`; fall back to `last` if present.
                let values = decoded.mid ?? decoded.last ?? []
                var quotes: [String: Quote] = [:]
                for (index, symbol) in symbols.enumerated() where index < values.count {
                    quotes[symbol] = Quote(
                        price: values[index],
                        change: decoded.change?[safe: index] ?? 0,
                        changePct: decoded.changepct?[safe: index] ?? 0
                    )
                }
                completion(.success(quotes))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
}

private struct PricesResponse: Decodable {
    let s: String
    let symbol: [String]?
    let mid: [Double]?
    let last: [Double]?
    let change: [Double]?
    let changepct: [Double]?
    let updated: [Int]?
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

enum TickerError: LocalizedError {
    case noData
    var errorDescription: String? { "No data received from Market Data" }
}
