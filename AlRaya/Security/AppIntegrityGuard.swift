import Foundation
import CryptoKit
import SwiftUI
import UIKit

/// Cryptographically verified, obfuscated rights & branding container.
/// Rights strings are stored exclusively as position-salted XOR byte sequences
/// and verified at runtime against a masked SHA-256 digest using CryptoKit.
enum AppIntegrityGuard {
    private static let key: [UInt8] = [
        0x5A, 0xC3, 0x91, 0x2F, 0xE7, 0x48,
        0xB6, 0x1D, 0x73, 0xA4, 0x6E, 0xD2
    ]

    private static let _telegramURL: [UInt8] = [
        166, 215, 12, 235, 154, 74, 217, 76, 229, 26, 192, 155,
        37, 11, 73, 173, 116, 64, 210, 224, 38, 12, 198
    ]

    private static let _websiteURL: [UInt8] = [
        227, 100, 247, 177, 107, 244, 164, 150, 77, 217, 162, 7,
        53, 181, 179, 101, 241, 225, 179, 18, 226, 148, 60, 205, 108, 245
    ]

    private static let _shareURL: [UInt8] = [
        96, 223, 77, 80, 213, 169, 142, 107, 234, 79, 116, 66,
        169, 192, 92, 210, 94, 216, 82, 191, 235, 90, 160, 221, 135, 27, 152
    ]

    private static let _creditLine: [UInt8] = [
        11, 187, 17, 59, 155, 145, 212, 61, 183, 155, 178, 60, 187, 133, 37, 98,
        47, 170, 121, 165, 154, 84, 43, 31, 147, 49, 153, 140, 234, 67, 196, 165,
        38, 227, 7, 180, 40, 29, 183, 18, 56, 93, 129, 153, 18, 209, 146, 84,
        27, 171, 0, 63, 19, 222, 180, 94, 54, 106, 180, 76, 173, 148, 20, 138, 182
    ]

    private static let _brandName: [UInt8] = [
        209, 119, 79, 71, 169, 62, 21, 175, 114, 184, 68, 148,
        149, 76, 233, 199, 159, 1, 129, 130, 87
    ]

    private static let _appName: [UInt8] = [
        32, 201, 50, 157, 84, 100, 174, 53, 62, 62, 255, 4
    ]

    private static let _telegramDisplay: [UInt8] = [
        50, 221, 108, 193, 18, 58, 143, 189, 205, 59, 237, 27, 121, 59
    ]

    private static let _websiteDisplay: [UInt8] = [
        122, 69, 168, 112, 212, 131, 163, 44, 90, 142, 24, 141, 37, 136, 46, 34, 141, 115
    ]

    private static let _copyrightLine: [UInt8] = [
        9, 88, 180, 59, 19, 53, 164, 38, 245, 172, 93, 166, 17, 224, 4, 35,
        132, 162, 168, 10, 147, 232, 103, 62, 145, 209, 60, 135, 155, 191, 60, 175,
        133, 37, 98, 53, 164, 128, 249, 229, 39, 119, 112, 225, 65, 241, 222, 148,
        25, 79, 93, 86, 137, 87, 198, 86, 77, 220, 123
    ]

    private static let _digestMask: [UInt8] = [
        38, 252, 10, 192, 129, 192, 21, 110, 254, 61, 152, 114, 202, 43, 241, 154,
        172, 242, 194, 138, 17, 8, 7, 74, 15, 209, 73, 147, 153, 209, 233, 190
    ]

    private static func reveal(_ bytes: [UInt8], salt: Int) -> String {
        var out = [UInt8]()
        out.reserveCapacity(bytes.count)
        for (i, b) in bytes.enumerated() {
            let k = key[(i + salt) % key.count] ^ UInt8((i * 37 + salt * 13) & 0xFF)
            out.append(b ^ k)
        }
        return String(decoding: out, as: UTF8.self)
    }

    static var telegramURLString: String { reveal(_telegramURL, salt: 1) }
    static var websiteURLString: String { reveal(_websiteURL, salt: 2) }
    static var shareURLString: String { reveal(_shareURL, salt: 3) }
    static var creditLine: String { reveal(_creditLine, salt: 4) }
    static var brandName: String { reveal(_brandName, salt: 5) }
    static var appName: String { reveal(_appName, salt: 6) }
    static var telegramDisplay: String { reveal(_telegramDisplay, salt: 7) }
    static var websiteDisplay: String { reveal(_websiteDisplay, salt: 8) }
    static var copyrightLine: String { reveal(_copyrightLine, salt: 9) }

    static var telegramURL: URL? { URL(string: telegramURLString) }
    static var websiteURL: URL? { URL(string: websiteURLString) }
    static var shareURL: URL {
        URL(string: shareURLString) ?? URL(string: websiteURLString)!
    }

    /// Verifies cryptographic SHA-256 integrity of all rights data and core brand assets.
    static func verifyIntegrity() -> Bool {
        let payload = [
            telegramURLString,
            websiteURLString,
            shareURLString,
            creditLine,
            brandName,
            appName,
            copyrightLine
        ].joined(separator: "|")

        let computed = Array(SHA256.hash(data: Data(payload.utf8)))
        let expected: [UInt8] = _digestMask.enumerated().map { idx, b in
            b ^ key[idx % key.count] ^ UInt8((idx * 53 + 19) & 0xFF)
        }

        guard computed == expected else { return false }
        guard UIImage(named: "AppLogo") != nil else { return false }

        if let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
           displayName != appName {
            return false
        }

        return true
    }
}

struct TamperBlockedView: View {
    var body: some View {
        ZStack {
            AlRayaTheme.background.ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundColor(AlRayaTheme.liveRed)

                Text("تم اكتشاف تعديل غير مصرح به")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)

                Text("تم إيقاف التطبيق لحماية حقوق المطور. يرجى تحميل النسخة الأصلية من المصدر الرسمي.")
                    .font(.system(size: 14))
                    .foregroundColor(AlRayaTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
