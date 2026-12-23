import AppKit

#if DEBUG
CaptureCheck.runIfAsked()
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
