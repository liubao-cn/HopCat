import CryptoKit
import Foundation

// 更新说明的签名工具，只在发布时用，不会打进软件里。
//   new 文件                生成密钥，打印公钥（要写进 UpdateNote.publicKey）
//   sign 密钥 说明.json      打印签好名的更新说明
let a = CommandLine.arguments
switch a.count > 2 ? a[1] : "" {
case "new":
    let k = Curve25519.Signing.PrivateKey()
    try Data(k.rawRepresentation.base64EncodedString().utf8).write(to: URL(fileURLWithPath: a[2]), options: .withoutOverwriting)
    print("公钥：\(k.publicKey.rawRepresentation.base64EncodedString())")
case "sign" where a.count == 4:
    let raw = Data(base64Encoded: try String(contentsOfFile: a[2], encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))!
    let k = try Curve25519.Signing.PrivateKey(rawRepresentation: raw), p = try Data(contentsOf: URL(fileURLWithPath: a[3]))
    let out = try JSONSerialization.data(withJSONObject: ["payload": p.base64EncodedString(), "signature": try k.signature(for: p).base64EncodedString()], options: [.sortedKeys])
    print(String(decoding: out, as: UTF8.self))
default: print("用法：update-key.swift new 文件 | sign 密钥 说明.json"); exit(2)
}
