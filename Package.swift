// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "MarketDataStockbar",
    platforms: [.macOS(.v11)],
    targets: [
        // Thin Objective-C wrapper around the private DFR / Touch Bar APIs that
        // let an app place a persistent item in the Control Strip.
        .target(name: "TouchBarPrivate"),
        .executableTarget(
            name: "MarketDataStockbar",
            dependencies: ["TouchBarPrivate"],
            linkerSettings: [
                // DFRElementSetControlStripPresenceForIdentifier / DFRSystemModalShowsCloseBoxWhenFrontMost
                // live in this private framework.
                .unsafeFlags([
                    "-F", "/System/Library/PrivateFrameworks",
                    "-framework", "DFRFoundation",
                ])
            ]
        ),
    ]
)
