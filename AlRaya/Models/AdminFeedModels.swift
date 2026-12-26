import Foundation

struct RemoteAppConfig: Codable {
    var maintenanceMode: Bool = false
    var maintenanceMessage: String = "التطبيق تحت الصيانة حالياً لتحديث البثوث، يرجى المحاولة بعد قليل."
    var bannerEnabled: Bool = false
    var bannerText: String = ""
    var bannerLink: String = ""
    var minAppVersion: String = "1.0.0"
    var forceUpdate: Bool = false
    var updateUrl: String = ""
    var updateMessage: String = "يتوفر إصدار جديد من تطبيق الراية."
    var todSectionEnabled: Bool = true
    var todTitle: String = "قسم TOD"
    var hideIptvOrg: Bool = false
}

struct RemoteAdminChannel: Codable {
    let id: String
    let name: String
    let streamUrl: String
    let backupStreamUrl: String?
    let logoUrl: String?
    let category: String?
    let countryCode: String?
    let quality: String?
    let isTod: Bool?
    let isFeatured: Bool?
    let priority: Int?
    let userAgent: String?
    let referrer: String?

    func toTVChannel() -> TVChannel {
        let code = (countryCode?.isEmpty == false) ? countryCode!.uppercased() : "QA"
        let cat = (category?.isEmpty == false) ? category!.lowercased() : "sports"
        let q = (quality?.isEmpty == false) ? quality : "1080p"

        var sources: [StreamSource] = [
            StreamSource(
                id: "admin_\(id)_primary",
                url: streamUrl,
                title: name,
                quality: q,
                userAgent: (userAgent?.isEmpty == false) ? userAgent : nil,
                referrer: (referrer?.isEmpty == false) ? referrer : nil,
                labels: []
            )
        ]

        if let backup = backupStreamUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
           backup.hasPrefix("http://") || backup.hasPrefix("https://") {
            sources.append(
                StreamSource(
                    id: "admin_\(id)_backup",
                    url: backup,
                    title: "\(name) (بديل)",
                    quality: q,
                    userAgent: (userAgent?.isEmpty == false) ? userAgent : nil,
                    referrer: (referrer?.isEmpty == false) ? referrer : nil,
                    labels: []
                )
            )
        }

        // Prefix ID with "bein_" when marked isTod so it automatically appears in TOD section & top priority
        let channelID = (isTod == true) ? "bein_admin_\(id)" : "admin_\(id)"

        return TVChannel(
            id: channelID,
            name: name,
            altNames: (isTod == true) ? ["beIN", "TOD"] : [],
            countryCode: code,
            countryNameAr: IPTVLocalization.countryNameAr(code: code, fallback: code),
            countryNameEn: code,
            countryFlag: IPTVLocalization.flagEmoji(for: code),
            categories: [cat],
            logoURL: (logoUrl?.isEmpty == false) ? logoUrl : nil,
            streams: sources,
            website: nil,
            isCustom: true
        )
    }
}

struct RemoteFeaturedMatch: Identifiable, Hashable, Codable {
    let id: String
    let homeTeam: String
    let awayTeam: String
    let league: String
    let kickoffTime: String
    let status: String
    let channelName: String
    let streamUrl: String

    var isLive: Bool {
        status.lowercased() == "live"
    }

    var statusLabelAr: String {
        switch status.lowercased() {
        case "live": return "مباشر الآن"
        case "finished": return "انتهت"
        default: return "قريباً"
        }
    }

    func toTVChannel() -> TVChannel {
        let matchTitle = "\(homeTeam) × \(awayTeam)"
        let source = StreamSource(
            id: "match_\(id)_src",
            url: streamUrl,
            title: channelName.isEmpty ? matchTitle : channelName,
            quality: "HD",
            userAgent: nil,
            referrer: nil,
            labels: []
        )
        return TVChannel(
            id: "bein_match_\(id)",
            name: "\(matchTitle) — \(channelName)",
            altNames: [homeTeam, awayTeam, league, "beIN", "TOD"],
            countryCode: "QA",
            countryNameAr: league.isEmpty ? "مباراة اليوم" : league,
            countryNameEn: league,
            countryFlag: "⚽️",
            categories: ["sports"],
            logoURL: nil,
            streams: [source],
            website: nil,
            isCustom: true
        )
    }
}

struct AdminFeedResponse: Codable {
    let config: RemoteAppConfig?
    let channels: [RemoteAdminChannel]?
    let matches: [RemoteFeaturedMatch]?
    let hiddenChannelIds: [String]?
}
