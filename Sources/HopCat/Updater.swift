import AppKit
import CryptoKit
import HopCatCore
import Security

/// 在线升级：查新版、下载、核对签名、换掉自己、重新打开。
final class Updater: NSObject, ObservableObject, URLSessionDownloadDelegate {
    enum State: Equatable { case idle, checking, latest, found, loading(Double), installing, failed(String) }
    private struct Problem: Error { let text: String; init(_ t: String) { text = t } }

    static let shared = Updater()
    static let page = URL(string: "https://github.com/liubao-cn/HopCat/releases/latest")!
    static let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    @Published private(set) var state = State.idle
    @Published private(set) var note: UpdateNote?
    private let store = UserDefaults.standard
    private lazy var net: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 25; c.timeoutIntervalForResource = 1200; return URLSession(configuration: c, delegate: self, delegateQueue: .main) }()

    // MARK: 查
    /// 一天最多自己查一次。查不到就算了，不打扰你
    func checkIfDue() {
        guard Prefs.shared.checks, note == nil, Date().timeIntervalSince(store.object(forKey: "lastCheck") as? Date ?? .distantPast) > 86400 else { return }
        check(quietly: true)
    }
    func check(quietly: Bool = false) {
        switch state { case .checking, .loading, .installing: return; default: state = .checking }
        /* 地址可以换，方便测试。换到哪都没用：签名对不上就不认 */
        let feed = store.string(forKey: "updateFeed").flatMap(URL.init) ?? URL(string: "https://github.com/liubao-cn/HopCat/releases/latest/download/update.json")!
        net.dataTask(with: URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData)) { [self] data, reply, _ in
            guard let data, (reply as? HTTPURLResponse)?.statusCode ?? 200 == 200 else { state = quietly ? .idle : .failed("连不上 GitHub，过会儿再试，或去下载页看看"); return }
            guard let n = UpdateNote.open(data) else { state = quietly ? .idle : .failed("拿到的更新说明不对，先别升级"); return }
            store.set(Date(), forKey: "lastCheck")
            let fits = ProcessInfo.processInfo.isOperatingSystemAtLeast(Self.system(n.minimumSystem))
            if UpdateNote.isNewer(n.version, than: Self.current), fits { note = n; state = .found } else { note = nil; state = .latest }
        }.resume()
    }
    private static func system(_ s: String) -> OperatingSystemVersion { let p = s.split(separator: ".").map { Int($0) ?? 0 } + [0, 0, 0]; return OperatingSystemVersion(majorVersion: p[0], minorVersion: p[1], patchVersion: p[2]) }

    // MARK: 装
    /// 为什么不能自己换；能换就是空
    private var obstacle: String? {
        let here = Bundle.main.bundleURL
        if !LoginItem.placed { return "先把跳坞猫拖进「应用程序」再升级" }
        if !FileManager.default.isWritableFile(atPath: here.deletingLastPathComponent().path) || !FileManager.default.isWritableFile(atPath: here.path) { return "没有权限改「应用程序」文件夹，请到下载页手动安装" }
        return Self.signedByUs ? nil : "这是自己编译的版本，请到下载页安装正式版"
    }
    func install() {
        guard let note else { return }
        switch state { case .found, .failed: break; default: return }
        if let obstacle { state = .failed(obstacle); return }
        state = .loading(0); net.downloadTask(with: note.url).resume()
    }

    func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten n: Int64, totalBytesExpectedToWrite _: Int64) {
        guard let note else { return }
        if n > note.size { t.cancel() } else { state = .loading(Double(n) / Double(max(note.size, 1))) }
    }
    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError e: Error?) { if e != nil, case .loading = state { state = .failed("下载断了，再试一次，或去下载页手动安装") } }
    func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo file: URL) {
        guard let note, (t.response as? HTTPURLResponse)?.statusCode ?? 200 == 200, let data = try? Data(contentsOf: file) else { state = .failed("下载断了，再试一次，或去下载页手动安装"); return }
        state = .installing
        DispatchQueue.global(qos: .userInitiated).async {
            do { try Self.replace(with: data, note); DispatchQueue.main.async { Self.reopen() } }
            catch { let why = (error as? Problem)?.text ?? "没装上：\(error.localizedDescription)"; DispatchQueue.main.async { self.state = .failed(why) } }
        }
    }

    /// 核对下载的内容，通过了才换掉现在这份。中途出错时原来的还在
    private static func replace(with zip: Data, _ note: UpdateNote) throws {
        guard zip.count == note.size, SHA256.hash(data: zip).map({ String(format: "%02x", $0) }).joined() == note.sha256 else { throw Problem("下载的文件不完整，再试一次") }
        let fm = FileManager.default, here = Bundle.main.bundleURL, box = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true); defer { try? fm.removeItem(at: box) }
        let file = box.appendingPathComponent("new.zip"); try zip.write(to: file)
        let unzip = Process(); unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto"); unzip.arguments = ["-x", "-k", file.path, box.path]; try unzip.run(); unzip.waitUntilExit()
        let new = box.appendingPathComponent("HopCat.app"), info = NSDictionary(contentsOf: new.appendingPathComponent("Contents/Info.plist"))
        guard unzip.terminationStatus == 0, info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier, info?["CFBundleShortVersionString"] as? String == note.version, sameSigner(new) else { throw Problem("新版的签名对不上，没有安装") }
        _ = try fm.replaceItemAt(here, withItemAt: new)
    }

    /// 等自己退干净，再打开新的
    private static func reopen() {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.1; done; /bin/sleep 0.4; /usr/bin/open \"$2\" --args --upgraded \"$3\"", "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath, current]
        do { try p.run(); NSApp.terminate(nil) } catch { shared.state = .failed("新版装好了，退出跳坞猫再打开就行") }
    }

    // MARK: 签名
    /// 现在这份软件的签名要求。新版必须满足同一条，这样权限也跟着保留
    private static var requirement: SecRequirement? {
        var me: SecCode?, file: SecStaticCode?, r: SecRequirement?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &file) == errSecSuccess, let file, SecCodeCopyDesignatedRequirement(file, [], &r) == errSecSuccess else { return nil }
        return r
    }
    private static var signedByUs: Bool { var s: CFString?; guard let r = requirement, SecRequirementCopyString(r, [], &s) == errSecSuccess else { return false }; return (s as String?)?.contains("certificate leaf") == true }
    private static func sameSigner(_ app: URL) -> Bool {
        var c: SecStaticCode?; guard let r = requirement, SecStaticCodeCreateWithPath(app as CFURL, [], &c) == errSecSuccess, let c else { return false }
        return SecStaticCodeCheckValidity(c, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode), r) == errSecSuccess
    }
}
