import AppKit

// Agent app: no Dock icon, lives in the menu bar + Touch Bar Control Strip.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
