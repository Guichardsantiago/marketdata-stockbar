# MarketData Stockbar — Touch Bar stock ticker tape

A trading-floor-style scrolling price banner for the **MacBook Pro Touch Bar**,
powered by the [Market Data](https://www.marketdata.app) real-time
`stocks/prices` endpoint.

It puts a 📈 button in the Touch Bar Control Strip; tapping it presents a
full-width, continuously scrolling ticker tape of your configured symbols.
Each entry shows the SmartMid price plus the day's change and percent, colored
**green** when up and **red** when down vs. the previous close (the `prices`
endpoint returns `change` and `changepct` alongside the price).

It also installs a small 📈 menu-bar item for Show/Hide, Refresh, and a
**Settings…** window to manage symbols and the other options.

## Requirements

- A Mac **with a Touch Bar** (the Touch Bar was discontinued; the last model
  with one was the 13" MacBook Pro, M2 2022). On a Mac without a Touch Bar this
  builds and runs but there is nowhere to show the tape.
- Xcode command-line tools (`swift` 5.7+).
- A **Market Data API token**. The app needs one to fetch prices — **sign up at
  https://marketdata.app to get a token** (the free tier works). `AAPL` is
  queryable without a token for testing, but every other symbol requires one.
  Add the token in the **Settings…** window, or via the `MARKETDATA_TOKEN`
  environment variable. Your token is stored locally in
  `~/.config/marketdata-stockbar/config.json` and is never committed to the repo.

## Build & run

```bash
cd stocks-touchbar
swift run            # builds and launches; runs as a menu-bar agent (no Dock icon)
```

To stop it, use **Quit** from the 📈 menu-bar item (or Ctrl-C in the terminal).

For a standalone build:

```bash
swift build -c release
.build/release/MarketDataStockbar
```

### Bundle as a .app

To produce a proper, ad-hoc-signed **MarketData Stockbar.app** (a menu-bar
agent — `LSUIElement`, no Dock icon) that you can launch from Finder and that
shows up by name in Activity Monitor:

```bash
./bundle.sh           # builds release + assembles & signs MarketData Stockbar.app
open "MarketData Stockbar.app"
```

Move it to `/Applications` if you want it permanently installed. Control Strip
presence is most reliable from this bundled, code-signed form.

## Configuration

On first launch a starter config is written to:

```
~/.config/marketdata-stockbar/config.json
```

(A config from the former `~/.config/marketticker/` name is migrated
automatically on first launch.)

```json
{
  "token": "YOUR_MARKETDATA_TOKEN",
  "symbols": ["AAPL", "MSFT", "GOOGL", "AMZN", "NVDA", "TSLA", "SPY"],
  "refreshSeconds": 60,
  "scrollPointsPerSecond": 40
}
```

- `token` — your Market Data token. The `MARKETDATA_TOKEN` environment variable,
  if set, overrides this.
- `symbols` — the tickers to display, in order.
- `refreshSeconds` — how often to re-poll prices.
- `scrollPointsPerSecond` — scroll speed of the tape.

Edit these from the menu-bar **Settings…** window (add/remove symbols with the
**+** / **−** buttons, set the token, refresh interval, and scroll speed).
Saving applies everything live — no restart needed. The file can also be edited
by hand; the `MARKETDATA_TOKEN` environment variable overrides the token.

## How it works

- `stocks/prices` is called as a single bulk request:
  `GET https://api.marketdata.app/v1/stocks/prices/?symbols=AAPL,MSFT,...`
  with `Authorization: Bearer <token>`. One request covers all symbols and
  returns `mid`, `change`, and `changepct` (a fraction — `0.0016` = `0.16%`).
- `Sources/TouchBarPrivate` is a thin Objective-C shim over the private
  `DFRFoundation` SPIs (`DFRElementSetControlStripPresenceForIdentifier`,
  `addSystemTrayItem:`, `presentSystemModalTouchBar:systemTrayItemIdentifier:`)
  that let a non-frontmost app keep an item in the Control Strip — the same
  approach used by [Pock](https://github.com/pigigaldi/Pock).
- `TickerView` tiles enough identical text layers to cover the bar width plus a
  spare and animates them left by exactly one copy-width on an infinite loop,
  for a seamless marquee. A data refresh resumes at the current scroll phase so
  prices update without the tape jumping back to the start.

## Caveats

- This relies on **private/undocumented APIs**. They've been stable for years
  but are not App Store safe and could change between macOS releases.
- If the Control Strip item doesn't appear from a bare `swift run`, run
  `./bundle.sh` and launch the resulting **MarketData Stockbar.app** — Control
  Strip presence is most reliable from a bundled, code-signed app.
- The free Market Data plan limits real-time bulk symbol requests; if multiple
  symbols return no data, confirm your plan covers them (or test with `AAPL`).
