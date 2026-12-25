import AppKit

if CommandLine.arguments.contains("--diagnose") { Diagnose.run(); exit(0) }
if let i = CommandLine.arguments.firstIndex(of: "--make-icon"), CommandLine.arguments.count > i + 1 { AppIcon.write(to: CommandLine.arguments[i + 1]); exit(0) }

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
