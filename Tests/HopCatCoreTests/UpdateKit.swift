import CryptoKit
import Foundation
@testable import HopCatCore

/// 造假的更新说明，给检查用。和 Testing 分开放，原因见 SheetKit。
enum UpdateKit {
    static let mine = Curve25519.Signing.PrivateKey(), other = Curve25519.Signing.PrivateKey()
    static var key: String { mine.publicKey.rawRepresentation.base64EncodedString() }
    static func payload(_ v: String) -> Data { Data(#"{"version":"\#(v)","url":"https://example.com/HopCat.zip","sha256":"ab","size":10,"minimumSystem":"14.0","notes":"- 改了点东西"}"#.utf8) }
    static func seal(_ p: Data, by k: Curve25519.Signing.PrivateKey = mine, as shown: Data? = nil) -> Data {
        try! JSONSerialization.data(withJSONObject: ["payload": (shown ?? p).base64EncodedString(), "signature": try! k.signature(for: p).base64EncodedString()])
    }
    static func opened(_ d: Data) -> String? { UpdateNote.open(d, key: key)?.version }
    static let good = seal(payload("1.2.0")), forged = seal(payload("1.2.0"), by: other), edited = seal(payload("1.2.0"), as: payload("9.9.9"))
    static let junk = [Data(), Data("<html>404</html>".utf8), Data(#"{"payload":"","signature":""}"#.utf8), payload("1.2.0"), Data(count: 300_000)]
    static var shippedKeyWorks: Bool { Data(base64Encoded: UpdateNote.publicKey)?.count == 32 }
}
