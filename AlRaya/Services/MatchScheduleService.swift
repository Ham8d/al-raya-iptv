import Foundation

struct OpenMatchLeague: Identifiable, Hashable, Codable {
    let id: String        // Short filter code (e.g. "IRQ", "ENG", "UCL")
    let folder: String    // Folder in oladeeayo/open-matchday/data/
    let nameAr: String
    let shortNameAr: String
    let flag: String
    let priority: Int
}

struct ScheduledMatch: Identifiable, Hashable, Codable {
    let id: String
    let leagueID: String
    let leagueNameAr: String
    let leagueFlag: String
    let leaguePriority: Int
    let roundLabel: String
    let homeTeam: String
    let awayTeam: String
    let kickoffDate: Date
    let hasExactTime: Bool
    let isBigMatch: Bool

    var formattedLocalTime: String {
        guard hasExactTime else { return "لم يحدد" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.timeZone = .current
        f.dateFormat = "h:mm a"
        return f.string(from: kickoffDate)
    }

    var formattedLocalDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.timeZone = .current
        f.dateFormat = "d MMMM"
        return f.string(from: kickoffDate)
    }
}

struct CachedMatchSchedule: Codable {
    let matches: [ScheduledMatch]
    let updatedAt: Date
}

final class MatchScheduleService {
    static let shared = MatchScheduleService()

    static let supportedLeagues: [OpenMatchLeague] = [
        OpenMatchLeague(id: "IRQ", folder: "IRQ_1_stars-league", nameAr: "دوري نجوم العراق", shortNameAr: "العراق", flag: "🇮🇶", priority: 1),
        OpenMatchLeague(id: "UCL", folder: "UEFA_1_champions-league", nameAr: "دوري أبطال أوروبا", shortNameAr: "الأبطال", flag: "🏆", priority: 2),
        OpenMatchLeague(id: "ENG", folder: "ENG_1_premier-league", nameAr: "الدوري الإنجليزي الممتاز", shortNameAr: "الإنجليزي", flag: "🏴󠁧󠁢󠁥󠁮󠁧󠁿", priority: 3),
        OpenMatchLeague(id: "ESP", folder: "ESP_1_la-liga", nameAr: "الدوري الإسباني", shortNameAr: "الإسباني", flag: "🇪🇸", priority: 4),
        OpenMatchLeague(id: "SAU", folder: "SAU_1_pro-league", nameAr: "دوري روشن السعودي", shortNameAr: "السعودي", flag: "🇸🇦", priority: 5),
        OpenMatchLeague(id: "ITA", folder: "ITA_1_serie-a", nameAr: "الدوري الإيطالي", shortNameAr: "الإيطالي", flag: "🇮🇹", priority: 6),
        OpenMatchLeague(id: "GER", folder: "GER_1_bundesliga", nameAr: "الدوري الألماني", shortNameAr: "الألماني", flag: "🇩🇪", priority: 7),
        OpenMatchLeague(id: "FRA", folder: "FRA_1_ligue-1", nameAr: "الدوري الفرنسي", shortNameAr: "الفرنسي", flag: "🇫🇷", priority: 8),
        OpenMatchLeague(id: "UEL", folder: "UEFA_1_europa-league", nameAr: "الدوري الأوروبي", shortNameAr: "الأوروبي", flag: "🇪🇺", priority: 9),
        OpenMatchLeague(id: "EGY", folder: "EGY_1_premier-league", nameAr: "الدوري المصري", shortNameAr: "المصري", flag: "🇪🇬", priority: 10)
    ]

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 35
        self.session = URLSession(configuration: config)
    }

    private var cacheFileURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("AlRaya", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("matches_cache.json")
    }

    func loadCache() -> CachedMatchSchedule? {
        guard let data = try? Data(contentsOf: cacheFileURL) else { return nil }
        return try? JSONDecoder().decode(CachedMatchSchedule.self, from: data)
    }

    func saveCache(_ cached: CachedMatchSchedule) {
        if let data = try? JSONEncoder().encode(cached) {
            try? data.write(to: cacheFileURL, options: [.atomic])
        }
    }

    func fetchAllUpcomingMatches() async -> [ScheduledMatch] {
        let leagues = Self.supportedLeagues
        var collected: [ScheduledMatch] = []

        await withTaskGroup(of: [ScheduledMatch].self) { group in
            for league in leagues {
                group.addTask { [session] in
                    await Self.fetchLeagueFixtures(league: league, session: session)
                }
            }
            for await leagueMatches in group {
                collected.append(contentsOf: leagueMatches)
            }
        }

        // Keep matches from start of today up to 21 days ahead
        let startOfToday = Calendar.current.startOfDay(for: Date())
        let cutoff = Calendar.current.date(byAdding: .day, value: 21, to: startOfToday) ?? Date()

        let filtered = collected.filter { match in
            match.kickoffDate >= startOfToday && match.kickoffDate <= cutoff
        }

        return filtered.sorted { lhs, rhs in
            if lhs.kickoffDate != rhs.kickoffDate {
                return lhs.kickoffDate < rhs.kickoffDate
            }
            return lhs.leaguePriority < rhs.leaguePriority
        }
    }

    private static func fetchLeagueFixtures(league: OpenMatchLeague, session: URLSession) async -> [ScheduledMatch] {
        let urls = [
            "https://cdn.jsdelivr.net/gh/oladeeayo/open-matchday@master/data/\(league.folder)/fixtures_2627.csv",
            "https://raw.githubusercontent.com/oladeeayo/open-matchday/master/data/\(league.folder)/fixtures_2627.csv"
        ]

        for urlStr in urls {
            guard let url = URL(string: urlStr) else { continue }
            var req = URLRequest(url: url)
            req.setValue("AlRayaIPTV/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let csv = String(data: data, encoding: .utf8) {
                let parsed = parseFixturesCSV(csv, league: league)
                if !parsed.isEmpty {
                    return parsed
                }
            }
        }
        return []
    }

    private static func parseFixturesCSV(_ csv: String, league: OpenMatchLeague) -> [ScheduledMatch] {
        let lines = csv.components(separatedBy: .newlines)
        guard lines.count > 1 else { return [] }

        let dateTimeParser = DateFormatter()
        dateTimeParser.locale = Locale(identifier: "en_US_POSIX")
        // open-matchday uses CET (UTC+1) convention for kickoff times
        dateTimeParser.timeZone = TimeZone(secondsFromGMT: 3600)
        dateTimeParser.dateFormat = "yyyy-MM-dd HH:mm"

        let dateOnlyParser = DateFormatter()
        dateOnlyParser.locale = Locale(identifier: "en_US_POSIX")
        dateOnlyParser.timeZone = TimeZone(secondsFromGMT: 3600)
        dateOnlyParser.dateFormat = "yyyy-MM-dd"

        var results: [ScheduledMatch] = []

        for (index, rawLine) in lines.dropFirst().enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }

            let cols = splitCSVRow(line)
            guard cols.count >= 5 else { continue }

            let gw = cols[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let dateStr = cols[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let timeStr = cols[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let rawHome = cols[3].trimmingCharacters(in: .whitespacesAndNewlines)
            let rawAway = cols[4].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !dateStr.isEmpty, !rawHome.isEmpty, !rawAway.isEmpty else { continue }

            let hasExactTime = !timeStr.isEmpty && timeStr.contains(":")
            let parsedDate: Date?
            if hasExactTime {
                parsedDate = dateTimeParser.date(from: "\(dateStr) \(timeStr)")
            } else {
                parsedDate = dateOnlyParser.date(from: dateStr)
            }
            guard let kickoff = parsedDate else { continue }

            let homeAr = localizeTeamName(rawHome)
            let awayAr = localizeTeamName(rawAway)
            let isBig = league.id == "UCL"
                || isGiantClub(rawHome)
                || isGiantClub(rawAway)

            let roundText = gw.isEmpty ? league.shortNameAr : "الجولة \(gw)"

            results.append(
                ScheduledMatch(
                    id: "\(league.id)_\(dateStr)_\(index)_\(rawHome.prefix(6))",
                    leagueID: league.id,
                    leagueNameAr: league.nameAr,
                    leagueFlag: league.flag,
                    leaguePriority: league.priority,
                    roundLabel: roundText,
                    homeTeam: homeAr,
                    awayTeam: awayAr,
                    kickoffDate: kickoff,
                    hasExactTime: hasExactTime,
                    isBigMatch: isBig
                )
            )
        }
        return results
    }

    private static func splitCSVRow(_ row: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        for char in row {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                fields.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        fields.append(current)
        return fields
    }

    private static func isGiantClub(_ name: String) -> Bool {
        let lower = name.lowercased()
        let giants = [
            "real madrid", "barcelona", "atlético", "atleti", "atletico",
            "man city", "manchester city", "liverpool", "arsenal", "chelsea",
            "man utd", "manchester united", "spurs", "tottenham", "newcastle",
            "bayern", "dortmund", "leverkusen",
            "inter", "milan", "juventus", "napoli", "roma",
            "paris", "psg", "marseille",
            "al hilal", "al nassr", "al ittihad", "al ahli",
            "al shorta", "al zawraa", "al quwa al jawiya", "al talaba", "zakho", "duhok", "erbil",
            "al ahly", "zamalek"
        ]
        return giants.contains { lower.contains($0) }
    }

    private static func localizeTeamName(_ raw: String) -> String {
        let key = raw.lowercased()
        let map: [String: String] = [
            // Iraq Stars League
            "al shorta": "الشرطة",
            "al zawraa": "الزوراء",
            "al quwa al jawiya": "القوة الجوية",
            "al talaba": "الطلبة",
            "zakho": "زاخو",
            "duhok": "دهوك",
            "erbil": "أربيل",
            "newroz": "نوروز",
            "al karkh": "الكرخ",
            "al minaa": "الميناء",
            "al naft": "النفط",
            "naft missan": "نفط ميسان",
            "al najaf": "النجف",
            "al kahrabaa": "الكهرباء",
            "al hudood": "الحدود",
            "karbala": "كربلاء",
            "al qasim": "القاسم",
            "diyala": "ديالى",
            "al mosul": "الموصل",
            "al gharraf": "الغراف",
            "al golan": "الجولان",
            // England
            "man city": "مانشستر سيتي",
            "manchester city": "مانشستر سيتي",
            "man utd": "مانشستر يونايتد",
            "manchester united": "مانشستر يونايتد",
            "liverpool": "ليفربول",
            "arsenal": "أرسنال",
            "chelsea": "تشيلسي",
            "spurs": "توتنهام",
            "tottenham": "توتنهام",
            "newcastle": "نيوكاسل",
            "aston villa": "أستون فيلا",
            "everton": "إيفرتون",
            "brighton": "برايتون",
            "fulham": "فولهام",
            "brentford": "برينتفورد",
            "crystal palace": "كريستال بالاس",
            "nott'm forest": "نوتنغهام فورست",
            "west ham": "وست هام",
            "bournemouth": "بورنموث",
            "leeds": "ليدز",
            "wolves": "وولفرهامبتون",
            "hull": "هال سيتي",
            "sunderland": "سندرلاند",
            "ipswich": "إيبسويتش",
            "coventry": "كوفنتري",
            // Spain
            "real madrid": "ريال مدريد",
            "fc barcelona": "برشلونة",
            "barcelona": "برشلونة",
            "atlético de madrid": "أتلتيكو مدريد",
            "atletico madrid": "أتلتيكو مدريد",
            "atleti": "أتلتيكو مدريد",
            "sevilla fc": "إشبيلية",
            "villarreal cf": "فياريال",
            "real sociedad": "ريال سوسيداد",
            "athletic club": "أتلتيك بلباو",
            "valencia cf": "فالنسيا",
            "rcd espanyol de barcelona": "إسبانيول",
            "getafe cf": "خيتافي",
            "rayo vallecano": "رايو فاييكانو",
            "ca osasuna": "أوساسونا",
            "celta": "سيلتا فيغو",
            // Saudi
            "al hilal": "الهلال",
            "al nassr": "النصر",
            "al ittihad": "الاتحاد",
            "al ahli": "الأهلي",
            "al shabab": "الشباب",
            "al ettifaq": "الاتفاق",
            "al taawoun": "التعاون",
            "al fateh": "الفتح",
            "al qadsiah": "القادسية",
            "al khaleej": "الخليج",
            "al fayha": "الفيحاء",
            "al riyadh": "الرياض",
            "al hazem": "الحزم",
            "al kholood": "الخلود",
            "neom sc": "نيوم",
            "abha": "أبها",
            // Italy / Germany / France / Europe
            "inter": "إنتر ميلان",
            "internazionale": "إنتر ميلان",
            "milan": "ميلان",
            "ac milan": "ميلان",
            "juventus": "يوفنتوس",
            "napoli": "نابولي",
            "roma": "روما",
            "lazio": "لاتسيو",
            "fiorentina": "فيورنتينا",
            "atalanta": "أتالانتا",
            "monza": "مونزا",
            "bayern munich": "بايرن ميونخ",
            "b. dortmund": "بوروسيا دورتموند",
            "borussia dortmund": "بوروسيا دورتموند",
            "bayer leverkusen": "باير ليفركوزن",
            "paris saint-germain": "باريس سان جيرمان",
            "psg": "باريس سان جيرمان",
            "marseille": "مارسيليا",
            "galatasaray": "غلطة سراي",
            "fc porto": "بورتو",
            "al ahly": "الأهلي المصري",
            "zamalek": "الزمالك"
        ]
        return map[key] ?? raw
    }
}
