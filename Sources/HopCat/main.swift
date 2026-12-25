import AppKit
import HopCatCore

if CommandLine.arguments.contains("--diagnose") { Diagnose.run(); exit(0) }
if let i = CommandLine.arguments.firstIndex(of: "--make-icon"), CommandLine.arguments.count > i + 1 { AppIcon.write(to: CommandLine.arguments[i + 1]); exit(0) }

/* 发布时用软件自己带的公钥核对一遍更新说明 */
if let i = CommandLine.arguments.firstIndex(of: "--check-note"), CommandLine.arguments.count > i + 1 {
    guard let d = FileManager.default.contents(atPath: CommandLine.arguments[i + 1]), let n = UpdateNote.open(d) else { print("签名对不上"); exit(1) }
    print("\(n.version) \(n.sha256) \(n.url)"); exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
