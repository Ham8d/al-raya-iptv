import Foundation

// MARK: - iptv-org API DTOs

struct APIChannel: Codable {
    let id: String
    let name: String
    let altNames: [String]?
    let network: String?
    let country: String?
    let categories: [String]?
    let isNsfw: Bool?
    let website: String?

    enum CodingKeys: String, CodingKey {
        case id, name, network, country, categories, website
        case altNames = "alt_names"
        case isNsfw = "is_nsfw"
    }
}

struct APIStream: Codable {
    let channel: String?
    let feed: String?
    let title: String?
    let url: String
    let referrer: String?
    let userAgent: String?
    let quality: String?
    let labels: [String]?

    enum CodingKeys: String, CodingKey {
        case channel, feed, title, url, referrer, quality, labels
        case userAgent = "user_agent"
    }
}

struct APILogo: Codable {
    let channel: String
    let feed: String?
    let inUse: Bool?
    let width: Int?
    let height: Int?
    let format: String?
    let url: String

    enum CodingKeys: String, CodingKey {
        case channel, feed, width, height, format, url
        case inUse = "in_use"
    }
}

struct APICountry: Codable {
    let name: String
    let code: String
    let languages: [String]?
    let flag: String?
}

struct APICategory: Codable {
    let id: String
    let name: String
    let description: String?
}

// MARK: - App Domain Models

struct StreamSource: Identifiable, Hashable, Codable {
    let id: String
    let url: String
    let title: String?
    let quality: String?
    let userAgent: String?
    let referrer: String?
    let labels: [String]

    var isGeoBlocked: Bool {
        labels.contains { $0.localizedCaseInsensitiveContains("geo") }
    }

    var isNot247: Bool {
        labels.contains { $0.localizedCaseInsensitiveContains("24/7") }
    }

    var qualityScore: Int {
        guard let q = quality?.lowercased() else { return 0 }
        if q.contains("2160") || q.contains("4k") { return 2160 }
        if q.contains("1080") { return 1080 }
        if q.contains("720") { return 720 }
        if q.contains("576") { return 576 }
        if q.contains("540") { return 540 }
        if q.contains("480") { return 480 }
        if q.contains("360") { return 360 }
        if q.contains("240") { return 240 }
        return 100
    }

    var isHLS: Bool {
        url.lowercased().contains(".m3u8") || url.lowercased().contains("hls")
    }

    func displayLabel(index: Int) -> String {
        var parts: [String] = ["بث \(index + 1)"]
        if let q = quality, !q.isEmpty {
            parts.append(q)
        }
        if isGeoBlocked {
            parts.append("مقيد جغرافياً")
        }
        return parts.joined(separator: " • ")
    }
}

struct TVChannel: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let altNames: [String]
    let countryCode: String
    let countryNameAr: String
    let countryNameEn: String
    let countryFlag: String
    let categories: [String]
    let logoURL: String?
    let streams: [StreamSource]
    let website: String?
    let isCustom: Bool

    var primaryStream: StreamSource? {
        streams.first
    }

    var bestQuality: String? {
        streams.compactMap { $0.quality }.first(where: { !$0.isEmpty })
    }

    var isAllGeoBlocked: Bool {
        !streams.isEmpty && streams.allSatisfy { $0.isGeoBlocked }
    }

    var primaryCategoryID: String {
        categories.first ?? "general"
    }

    var primaryCategoryAr: String {
        IPTVLocalization.categoryNameAr(for: primaryCategoryID)
    }

    private static let beINRegexPattern = #"(?i)(?:^|[^a-z])bein(?![a-z]*ing\b)(?:$|[^a-z]|sport|movie|series|drama|box|max|xtra|extra|news|hd|4k|en|ar|fr|tr|us|qa|mena|global|junior|gourmet|iz|connect|tod)"#

    var isBeINChannel: Bool {
        if name.range(of: Self.beINRegexPattern, options: .regularExpression) != nil {
            return true
        }
        if id.range(of: Self.beINRegexPattern, options: .regularExpression) != nil {
            return true
        }
        for alt in altNames {
            if alt.range(of: Self.beINRegexPattern, options: .regularExpression) != nil
                || alt.contains("بي إن")
                || alt.contains("بي ان")
                || alt.contains("بين سبورت") {
                return true
            }
        }
        return false
    }

    func matches(query: String) -> Bool {
        if name.localizedCaseInsensitiveContains(query) { return true }
        if countryNameAr.localizedCaseInsensitiveContains(query) { return true }
        if countryNameEn.localizedCaseInsensitiveContains(query) { return true }
        if countryCode.localizedCaseInsensitiveContains(query) { return true }
        if altNames.contains(where: { $0.localizedCaseInsensitiveContains(query) }) { return true }
        if categories.contains(where: { $0.localizedCaseInsensitiveContains(query) }) { return true }
        return false
    }
}

struct CountryGroup: Identifiable, Hashable, Codable {
    var id: String { code }
    let code: String
    let nameEn: String
    let nameAr: String
    let flag: String
    let channelCount: Int
    let isArab: Bool
}

struct CategoryGroup: Identifiable, Hashable, Codable {
    let id: String
    let nameEn: String
    let nameAr: String
    let sfSymbol: String
    let channelCount: Int
}

struct CustomPlaylist: Identifiable, Hashable, Codable {
    let id: UUID
    let name: String
    let url: String
    var channelCount: Int
    let addedAt: Date
}

struct CachedCatalog: Codable {
    let channels: [TVChannel]
    let countries: [CountryGroup]
    let categories: [CategoryGroup]
    let updatedAt: Date
}

// MARK: - Arabic Localization & Helpers

enum IPTVLocalization {
    static let arabCountryCodes: [String] = [
        "IQ", "SA", "EG", "AE", "QA", "KW", "JO", "LB",
        "SY", "PS", "MA", "DZ", "TN", "LY", "OM", "BH",
        "YE", "SD", "MR", "SO", "DJ", "KM"
    ]

    static let arabCountrySet: Set<String> = Set(arabCountryCodes)

    static let arabicLocale = Locale(identifier: "ar")

    static func countryNameAr(code: String, fallback: String) -> String {
        if code == "PS" { return "فلسطين" }
        if code == "IQ" { return "العراق" }
        if code == "AE" { return "الإمارات" }
        if code == "SA" { return "السعودية" }
        if code == "SY" { return "سوريا" }
        if code == "CUSTOM" { return "قائمة مخصصة" }
        if code == "INT" || code.isEmpty { return "دولي" }
        return arabicLocale.localizedString(forRegionCode: code) ?? fallback
    }

    static func flagEmoji(for countryCode: String) -> String {
        let code = countryCode.uppercased()
        if code == "CUSTOM" { return "📺" }
        guard code.count == 2 else { return "🌐" }
        let base: UInt32 = 127397
        var scalarView = String.UnicodeScalarView()
        for scalar in code.unicodeScalars {
            guard let regional = UnicodeScalar(base + scalar.value) else { return "🌐" }
            scalarView.append(regional)
        }
        return String(scalarView)
    }

    static func categoryNameAr(for id: String) -> String {
        switch id.lowercased() {
        case "news": return "أخبار"
        case "sports": return "رياضة"
        case "movies": return "أفلام"
        case "series": return "مسلسلات"
        case "kids": return "أطفال"
        case "animation": return "رسوم متحركة"
        case "documentary": return "وثائقيات"
        case "entertainment": return "ترفيه"
        case "religious": return "ديني"
        case "culture": return "ثقافة"
        case "music": return "موسيقى"
        case "education": return "تعليم"
        case "cooking": return "طبخ"
        case "comedy": return "كوميديا"
        case "business": return "أعمال واقتصاد"
        case "general": return "عام"
        case "family": return "عائلي"
        case "classic": return "كلاسيك"
        case "lifestyle": return "أسلوب حياة"
        case "science": return "علوم"
        case "travel": return "سفر وسياحة"
        case "weather": return "طقس"
        case "auto": return "سيارات"
        case "outdoor": return "طبيعة ومغامرات"
        case "legislative": return "برلماني وحكومي"
        case "public": return "قنوات عامة"
        case "relax": return "استرخاء"
        case "shop": return "تسوق"
        case "custom": return "قوائم مخصصة"
        default: return "متنوع"
        }
    }

    static func categorySymbol(for id: String) -> String {
        switch id.lowercased() {
        case "news": return "newspaper.fill"
        case "sports": return "sportscourt.fill"
        case "movies": return "film.fill"
        case "series": return "play.tv.fill"
        case "kids": return "figure.2.and.child.holdinghands"
        case "animation": return "sparkles.tv.fill"
        case "documentary": return "globe.europe.africa.fill"
        case "entertainment": return "star.fill"
        case "religious": return "moon.stars.fill"
        case "culture": return "books.vertical.fill"
        case "music": return "music.note.tv.fill"
        case "education": return "graduationcap.fill"
        case "cooking": return "fork.knife"
        case "comedy": return "face.smiling.fill"
        case "business": return "chart.line.uptrend.xyaxis"
        case "general": return "tv.fill"
        case "family": return "house.fill"
        case "classic": return "clock.arrow.circlepath"
        case "lifestyle": return "leaf.fill"
        case "science": return "atom"
        case "travel": return "airplane"
        case "weather": return "cloud.sun.fill"
        case "auto": return "car.fill"
        case "outdoor": return "mountain.2.fill"
        case "legislative": return "building.columns.fill"
        case "public": return "antenna.radiowaves.left.and.right"
        case "relax": return "waveform"
        case "shop": return "bag.fill"
        default: return "dot.radiowaves.left.and.right"
        }
    }
}
