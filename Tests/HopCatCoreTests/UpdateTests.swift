import Testing
@testable import HopCatCore

@Suite("在线升级") struct UpdateTests {
    @Test("发布者签过名的说明才认：换了密钥、改过内容、拿到的不是说明，都不认") func signature() {
        #expect(UpdateKit.opened(UpdateKit.good) == "1.2.0"); #expect(UpdateKit.opened(UpdateKit.forged) == nil); #expect(UpdateKit.opened(UpdateKit.edited) == nil)
        for d in UpdateKit.junk { #expect(UpdateKit.opened(d) == nil) }
        #expect(UpdateKit.shippedKeyWorks)
    }
    @Test("版本号按数字比；一样的、更旧的都不算新版") func versions() {
        for (a, b, newer) in [("1.10.0", "1.9.9", true), ("1.1", "1.0.9", true), ("2", "1.99.99", true), ("1.1.0", "1.1", false), ("1.0.0", "1.1.0", false), ("1.1.0", "1.1.0", false), ("", "1.0", false), ("abc", "1.0", false)] { #expect(UpdateNote.isNewer(a, than: b) == newer, "\(a) 对 \(b)") }
    }
}
