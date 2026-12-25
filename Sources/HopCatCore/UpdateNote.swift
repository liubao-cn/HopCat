import CryptoKit
import Foundation

/// 新版本的说明。发布时用私钥签过名，软件里只带公钥，所以别人改不了、也造不出来。
public struct UpdateNote: Codable, Equatable, Sendable {
    public let version: String, url: URL, sha256: String, size: Int, minimumSystem: String, notes: String

    public static let publicKey = "L/9gMyY4K+YigH4zQafn3MCLm/Nv3PoURg34PTiCRUc="

    /// 打开从网上拿到的说明。签名对不上就是空
    public static func open(_ data: Data, key: String = publicKey) -> UpdateNote? {
        struct Sealed: Codable { let payload: Data, signature: Data }
        guard data.count < 100_000, let s = try? JSONDecoder().decode(Sealed.self, from: data), let raw = Data(base64Encoded: key), let k = try? Curve25519.Signing.PublicKey(rawRepresentation: raw), k.isValidSignature(s.signature, for: s.payload) else { return nil }
        return try? JSONDecoder().decode(UpdateNote.self, from: s.payload)
    }

    public static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) { let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0; if p != q { return p > q } }
        return false
    }
}
