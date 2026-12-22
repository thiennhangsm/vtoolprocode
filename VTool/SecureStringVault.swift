import Foundation

/// Runtime decode for build-generated salted byte blobs.
enum SecureStringVault {
    private static let key: [UInt8] = [0xA7, 0x3E, 0x91, 0x5C, 0xF2, 0x18, 0x6D, 0xB4]

    static func decode(_ encoded: [UInt8]) -> String {
        var out = [UInt8]()
        out.reserveCapacity(encoded.count)
        for i in encoded.indices {
            out.append(encoded[i] ^ key[i % key.count])
        }
        return String(bytes: out, encoding: .utf8) ?? ""
    }

    static func decode(_ encoded: [UInt8], key buildKey: [UInt8], salt: UInt8) -> String {
        guard !buildKey.isEmpty else { return "" }
        var out = [UInt8]()
        out.reserveCapacity(encoded.count)
        var s = salt
        for i in encoded.indices {
            let k = buildKey[i % buildKey.count] ^ s
            out.append(encoded[i] ^ k)
            s = s &+ 37 &+ UInt8(truncatingIfNeeded: i)
        }
        return String(bytes: out, encoding: .utf8) ?? ""
    }
}
