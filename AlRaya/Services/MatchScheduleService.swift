import Foundation

struct OpenMatchLeague: Identifiable, Hashable, Codable {
    let id: String        // Short filter code (e.g. "IRQ", "ENG", "UCL")
    let folder: String    // Folder in oladeeayo/open-matchday/data/
    let espnSlug: String? // Optional ESPN soccer slug for club crests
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
    let homeLogoURL: String?
    let awayLogoURL: String?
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

private struct CachedClubLogos: Codable {
    let logos: [String: String]
    let updatedAt: Date
}

// MARK: - ESPN & TheSportsDB Logo DTOs

private struct ESPNTeamsResponse: Codable {
    struct Sport: Codable {
        let leagues: [League]?
    }
    struct League: Codable {
        let teams: [TeamWrapper]?
    }
    struct TeamWrapper: Codable {
        let team: Team?
    }
    struct Team: Codable {
        let displayName: String?
        let shortDisplayName: String?
        let name: String?
        let nickname: String?
        let logos: [Logo]?
    }
    struct Logo: Codable {
        let href: String?
    }
    let sports: [Sport]?
}

private struct SportsDBTeamsResponse: Codable {
    struct Team: Codable {
        let strTeam: String?
        let strTeamAlternate: String?
        let strBadge: String?
        let strTeamBadge: String?
    }
    let teams: [Team]?
}

final class MatchScheduleService {
    static let shared = MatchScheduleService()

    static let supportedLeagues: [OpenMatchLeague] = [
        OpenMatchLeague(id: "IRQ", folder: "IRQ_1_stars-league", espnSlug: "afc.champions", nameAr: "دوري نجوم العراق", shortNameAr: "العراق", flag: "🇮🇶", priority: 1),
        OpenMatchLeague(id: "UCL", folder: "UEFA_1_champions-league", espnSlug: "uefa.champions", nameAr: "دوري أبطال أوروبا", shortNameAr: "الأبطال", flag: "🏆", priority: 2),
        OpenMatchLeague(id: "ENG", folder: "ENG_1_premier-league", espnSlug: "eng.1", nameAr: "الدوري الإنجليزي الممتاز", shortNameAr: "الإنجليزي", flag: "🏴󠁧󠁢󠁥󠁮󠁧󠁿", priority: 3),
        OpenMatchLeague(id: "ESP", folder: "ESP_1_la-liga", espnSlug: "esp.1", nameAr: "الدوري الإسباني", shortNameAr: "الإسباني", flag: "🇪🇸", priority: 4),
        OpenMatchLeague(id: "SAU", folder: "SAU_1_pro-league", espnSlug: "ksa.1", nameAr: "دوري روشن السعودي", shortNameAr: "السعودي", flag: "🇸🇦", priority: 5),
        OpenMatchLeague(id: "ITA", folder: "ITA_1_serie-a", espnSlug: "ita.1", nameAr: "الدوري الإيطالي", shortNameAr: "الإيطالي", flag: "🇮🇹", priority: 6),
        OpenMatchLeague(id: "GER", folder: "GER_1_bundesliga", espnSlug: "ger.1", nameAr: "الدوري الألماني", shortNameAr: "الألماني", flag: "🇩🇪", priority: 7),
        OpenMatchLeague(id: "FRA", folder: "FRA_1_ligue-1", espnSlug: "fra.1", nameAr: "الدوري الفرنسي", shortNameAr: "الفرنسي", flag: "🇫🇷", priority: 8),
        OpenMatchLeague(id: "UEL", folder: "UEFA_1_europa-league", espnSlug: "uefa.europa", nameAr: "الدوري الأوروبي", shortNameAr: "الأوروبي", flag: "🇪🇺", priority: 9),
        OpenMatchLeague(id: "EGY", folder: "EGY_1_premier-league", espnSlug: "caf.champions", nameAr: "الدوري المصري", shortNameAr: "المصري", flag: "🇪🇬", priority: 10)
    ]

    /// Verified fallback crests for Iraqi Stars League clubs (supplementing live ESPN & TheSportsDB lookups).
    private static let builtInClubLogos: [String: String] = [
        "al shorta": "https://r2.thesportsdb.com/images/media/team/badge/357uy81782794401.png",
        "al zawraa": "https://r2.thesportsdb.com/images/media/team/badge/1hkbtn1693029092.png",
        "zakho": "https://r2.thesportsdb.com/images/media/team/badge/yjxv851786942134.png",
        "duhok": "https://r2.thesportsdb.com/images/media/team/badge/4j4o8h1727195057.png",
        "erbil": "https://r2.thesportsdb.com/images/media/team/badge/b41q2g1624721445.png",
        "newroz": "https://r2.thesportsdb.com/images/media/team/badge/9liw3m1786942161.png",
        "al gharraf": "https://r2.thesportsdb.com/images/media/team/badge/yxrk491757871844.png",
        "al jolan": "https://r2.thesportsdb.com/images/media/team/badge/3m8aoq1786942038.png",
        "al golan": "https://r2.thesportsdb.com/images/media/team/badge/3m8aoq1786942038.png"
    ]

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 35
        self.session = URLSession(configuration: config)
    }

    private var cacheDirURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("AlRaya", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var cacheFileURL: URL {
        cacheDirURL.appendingPathComponent("matches_v2_cache.json")
    }

    private var logosCacheFileURL: URL {
        cacheDirURL.appendingPathComponent("club_logos_v2_cache.json")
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

    private func loadCachedLogos() -> [String: String]? {
        guard let data = try? Data(contentsOf: logosCacheFileURL),
              let cached = try? JSONDecoder().decode(CachedClubLogos.self, from: data),
              Date().timeIntervalSince(cached.updatedAt) < 7 * 24 * 3600,
              !cached.logos.isEmpty else {
            return nil
        }
        return cached.logos
    }

    private func saveCachedLogos(_ logos: [String: String]) {
        guard !logos.isEmpty else { return }
        let payload = CachedClubLogos(logos: logos, updatedAt: Date())
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: logosCacheFileURL, options: [.atomic])
        }
    }

    // MARK: - Fetch Club Crests (ESPN + TheSportsDB)

    private func fetchClubLogoMap() async -> [String: String] {
        if let cached = loadCachedLogos() {
            return cached
        }

        var map: [String: String] = Self.builtInClubLogos
        let espnSlugs = Array(Set(
            Self.supportedLeagues.compactMap { $0.espnSlug } + ["afc.cup", "caf.confed", "eng.2"]
        ))
        let sportsDBLeagues = [
            "Iraqi%20Premier%20League",
            "Egyptian%20Premier%20League"
        ]

        await withTaskGroup(of: [String: String].self) { group in
            for slug in espnSlugs {
                group.addTask { [session] in
                    await Self.fetchESPNLogos(slug: slug, session: session)
                }
            }
            for leagueQuery in sportsDBLeagues {
                group.addTask { [session] in
                    await Self.fetchSportsDBLogos(leagueQuery: leagueQuery, session: session)
                }
            }
            for await partial in group {
                for (k, v) in partial {
                    if map[k] == nil {
                        map[k] = v
                    }
                }
            }
        }

        saveCachedLogos(map)
        return map
    }

    private static let ambiguousSingleTokens: Set<String> = [
        "united", "city", "real", "athletic", "sporting", "olympique", "union", "al", "fc"
    ]

    private static func fetchESPNLogos(slug: String, session: URLSession) async -> [String: String] {
        guard let url = URL(string: "https://site.api.espn.com/apis/site/v2/sports/soccer/\(slug)/teams?limit=100") else {
            return [:]
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue("AlRayaIPTV/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(ESPNTeamsResponse.self, from: data) else {
            return [:]
        }

        var result: [String: String] = [:]
        for sport in decoded.sports ?? [] {
            for league in sport.leagues ?? [] {
                for wrapper in league.teams ?? [] {
                    guard let team = wrapper.team,
                          let href = team.logos?.first(where: { ($0.href?.isEmpty == false) })?.href else {
                        continue
                    }
                    let names = [team.displayName, team.shortDisplayName, team.name].compactMap { $0 }
                    for n in names {
                        let norm = normalizeClubKey(n)
                        if !norm.isEmpty && !ambiguousSingleTokens.contains(norm) {
                            result[norm] = href
                        }
                    }
                }
            }
        }
        return result
    }

    private static func fetchSportsDBLogos(leagueQuery: String, session: URLSession) async -> [String: String] {
        guard let url = URL(string: "https://www.thesportsdb.com/api/v1/json/123/search_all_teams.php?l=\(leagueQuery)") else {
            return [:]
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue("AlRayaIPTV/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(SportsDBTeamsResponse.self, from: data) else {
            return [:]
        }

        var result: [String: String] = [:]
        for team in decoded.teams ?? [] {
            guard let badge = (team.strBadge?.isEmpty == false ? team.strBadge : team.strTeamBadge),
                  badge.hasPrefix("http") else {
                continue
            }
            if let name = team.strTeam {
                let norm = normalizeClubKey(name)
                if !norm.isEmpty { result[norm] = badge }
            }
            if let alt = team.strTeamAlternate {
                for part in alt.split(separator: ",") {
                    let norm = normalizeClubKey(String(part))
                    if !norm.isEmpty { result[norm] = badge }
                }
            }
        }
        return result
    }

    // MARK: - Fetch Upcoming Matches + Attach Club Logos

    func fetchAllUpcomingMatches() async -> [ScheduledMatch] {
        async let logoMapTask = fetchClubLogoMap()

        let leagues = Self.supportedLeagues
        let logoMap = await logoMapTask
        var collected: [ScheduledMatch] = []

        await withTaskGroup(of: [ScheduledMatch].self) { group in
            for league in leagues {
                group.addTask { [session] in
                    await Self.fetchLeagueFixtures(league: league, logoMap: logoMap, session: session)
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

    private static func fetchLeagueFixtures(
        league: OpenMatchLeague,
        logoMap: [String: String],
        session: URLSession
    ) async -> [ScheduledMatch] {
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
                let parsed = parseFixturesCSV(csv, league: league, logoMap: logoMap)
                if !parsed.isEmpty {
                    return parsed
                }
            }
        }
        return []
    }

    private static func parseFixturesCSV(
        _ csv: String,
        league: OpenMatchLeague,
        logoMap: [String: String]
    ) -> [ScheduledMatch] {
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
            let homeLogo = resolveClubLogo(rawName: rawHome, logoMap: logoMap)
            let awayLogo = resolveClubLogo(rawName: rawAway, logoMap: logoMap)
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
                    homeLogoURL: homeLogo,
                    awayLogoURL: awayLogo,
                    kickoffDate: kickoff,
                    hasExactTime: hasExactTime,
                    isBigMatch: isBig
                )
            )
        }
        return results
    }

    // MARK: - Club Logo Matching Helpers

    private static func normalizeClubKey(_ raw: String) -> String {
        let folded = raw
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        let allowed = folded.map { ($0.isLetter || $0.isNumber || $0 == " ") ? $0 : " " }
        let stopWords: Set<String> = ["fc", "cf", "sc", "ac", "cd", "ud", "rcd", "ca", "club", "de", "as", "ss", "us", "ssc", "afc"]
        let tokens = String(allowed)
            .split(separator: " ")
            .map(String.init)
            .filter { !stopWords.contains($0) }
        return tokens.joined(separator: " ")
    }

    private static func resolveClubLogo(rawName: String, logoMap: [String: String]) -> String? {
        let lower = rawName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Check alias expansion for shortened provider names
        let aliases: [String: String] = [
            "man city": "manchester city",
            "man utd": "manchester united",
            "spurs": "tottenham hotspur",
            "nott'm forest": "nottingham forest",
            "wolves": "wolverhampton wanderers",
            "atleti": "atletico madrid",
            "b. dortmund": "borussia dortmund",
            "inter": "internazionale",
            "psg": "paris saint germain",
            "celta": "celta vigo",
            "hull": "hull city",
            "leeds": "leeds united",
            "ipswich": "ipswich town",
            "coventry": "coventry city",
            "sunderland": "sunderland",
            "newcastle": "newcastle united",
            "brighton": "brighton hove albion",
            "west ham": "west ham united",
            "al quwa al jawiya": "air force club",
            "al golan": "al jolan",
            "al kahraba": "al kahrabaa",
            "al shorta": "al shorta",
            "al zawraa": "al zawraa",
            "al talaba": "al talaba",
            "al minaa": "al minaa"
        ]

        let candidates = [rawName, aliases[lower]].compactMap { $0 }

        // Pass 1: Exact normalized match
        for cand in candidates {
            let norm = normalizeClubKey(cand)
            if !norm.isEmpty, let exact = logoMap[norm] {
                return exact
            }
        }

        // Pass 2: Safe deterministic token-subset match (prevents cross-club collisions)
        for cand in candidates {
            let norm = normalizeClubKey(cand)
            guard norm.count >= 4, !ambiguousSingleTokens.contains(norm) else { continue }
            let queryTokens = Set(norm.split(separator: " ").map(String.init))
            guard !queryTokens.isEmpty else { continue }

            var bestURL: String?
            var bestScore = Int.max

            for (key, url) in logoMap {
                guard key.count >= 4, !ambiguousSingleTokens.contains(key) else { continue }
                let keyTokens = Set(key.split(separator: " ").map(String.init))
                let isSubset = queryTokens.isSubset(of: keyTokens) || (keyTokens.count >= 2 && keyTokens.isSubset(of: queryTokens))
                if isSubset {
                    let diff = abs(key.count - norm.count)
                    if diff < bestScore {
                        bestScore = diff
                        bestURL = url
                    }
                }
            }
            if let bestURL = bestURL {
                return bestURL
            }
        }
        return nil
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
            "al karma": "الكرمة",
            "al minaa": "الميناء",
            "al naft": "النفط",
            "naft missan": "نفط ميسان",
            "al najaf": "النجف",
            "al kahraba": "الكهرباء",
            "al kahrabaa": "الكهرباء",
            "al hudood": "الحدود",
            "karbala": "كربلاء",
            "al qasim": "القاسم",
            "diyala": "ديالى",
            "al mosul": "الموصل",
            "al gharraf": "الغراف",
            "al golan": "الجولان",
            "ghaz al shamal": "غاز الشمال",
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
