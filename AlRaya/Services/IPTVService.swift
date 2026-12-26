import Foundation

enum IPTVServiceError: LocalizedError {
    case invalidURL
    case networkFailure(String)
    case emptyPlaylist

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "الرابط المدخل غير صالح."
        case .networkFailure(let detail):
            return "تعذر تحميل القنوات من الخادم: \(detail)"
        case .emptyPlaylist:
            return "لم يتم العثور على قنوات صالحة في هذه القائمة."
        }
    }
}

final class IPTVService {
    static let shared = IPTVService()

    private let baseAPI = "https://iptv-org.github.io/api"
    private let adminFeedURL = "https://al-raya-admin-771034125642.europe-west2.run.app/api/v1/app-feed"
    private let heartbeatURL = "https://al-raya-admin-771034125642.europe-west2.run.app/api/v1/heartbeat"
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 90
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    private var anonymousDeviceID: String {
        let key = "alraya.anonymousDeviceID"
        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let generated = UUID().uuidString
        UserDefaults.standard.set(generated, forKey: key)
        return generated
    }

    private var appVersionString: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    private var osVersionString: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion)"
    }

    // MARK: - Live Admin Panel Feed & User Analytics Heartbeat

    func fetchAdminFeed(deviceModel: String = "iPhone") async -> AdminFeedResponse? {
        guard let url = URL(string: adminFeedURL) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("AlRayaIPTV/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.setValue(anonymousDeviceID, forHTTPHeaderField: "X-Device-Id")
        request.setValue(appVersionString, forHTTPHeaderField: "X-App-Version")
        request.setValue(osVersionString, forHTTPHeaderField: "X-Os-Version")
        request.setValue(deviceModel, forHTTPHeaderField: "X-Device-Model")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try JSONDecoder().decode(AdminFeedResponse.self, from: data)
        } catch {
            return nil
        }
    }

    func sendHeartbeat(lastChannel: String?, deviceModel: String = "iPhone") async {
        guard let url = URL(string: heartbeatURL) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: String] = [
            "deviceId": anonymousDeviceID,
            "appVersion": appVersionString,
            "osVersion": osVersionString,
            "deviceModel": deviceModel
        ]
        if let ch = lastChannel, !ch.isEmpty {
            body["lastChannel"] = ch
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await session.data(for: request)
    }

    // MARK: - Cache Paths

    private var cacheFileURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("AlRaya", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("catalog_cache.json")
    }

    func loadCachedCatalog() -> CachedCatalog? {
        guard let data = try? Data(contentsOf: cacheFileURL) else { return nil }
        return try? JSONDecoder().decode(CachedCatalog.self, from: data)
    }

    func saveCachedCatalog(_ catalog: CachedCatalog) {
        if let data = try? JSONEncoder().encode(catalog) {
            try? data.write(to: cacheFileURL, options: [.atomic])
        }
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheFileURL)
    }

    // MARK: - Fetch Full World Catalog from iptv-org.github.io

    func fetchWorldCatalog() async throws -> CachedCatalog {
        async let channelsData = fetchData(from: "\(baseAPI)/channels.json")
        async let streamsData = fetchData(from: "\(baseAPI)/streams.json")
        async let logosData = fetchData(from: "\(baseAPI)/logos.json")
        async let countriesData = fetchData(from: "\(baseAPI)/countries.json")
        async let categoriesData = fetchData(from: "\(baseAPI)/categories.json")

        let (cData, sData, lData, coData, catData) = try await (
            channelsData, streamsData, logosData, countriesData, categoriesData
        )

        return try await Task.detached(priority: .userInitiated) {
            let decoder = JSONDecoder()
            let apiChannels = try decoder.decode([APIChannel].self, from: cData)
            let apiStreams = try decoder.decode([APIStream].self, from: sData)
            let apiLogos = (try? decoder.decode([APILogo].self, from: lData)) ?? []
            let apiCountries = (try? decoder.decode([APICountry].self, from: coData)) ?? []
            let apiCategories = (try? decoder.decode([APICategory].self, from: catData)) ?? []

            return Self.assembleCatalog(
                apiChannels: apiChannels,
                apiStreams: apiStreams,
                apiLogos: apiLogos,
                apiCountries: apiCountries,
                apiCategories: apiCategories
            )
        }.value
    }

    private func fetchData(from urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw IPTVServiceError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue("AlRayaIPTV/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw IPTVServiceError.networkFailure("رمز الاستجابة \(http.statusCode)")
            }
            return data
        } catch let error as IPTVServiceError {
            throw error
        } catch {
            throw IPTVServiceError.networkFailure(error.localizedDescription)
        }
    }

    private static func assembleCatalog(
        apiChannels: [APIChannel],
        apiStreams: [APIStream],
        apiLogos: [APILogo],
        apiCountries: [APICountry],
        apiCategories: [APICategory]
    ) -> CachedCatalog {
        // 1. Country lookup
        var countryMap: [String: APICountry] = [:]
        countryMap.reserveCapacity(apiCountries.count)
        for country in apiCountries {
            countryMap[country.code.uppercased()] = country
        }

        // 2. Best raster logo lookup per channel (iOS UIImage/AsyncImage renders PNG/JPEG/WebP, not SVG)
        var logoMap: [String: String] = [:]
        var logoScoreMap: [String: Int] = [:]
        for logo in apiLogos {
            let format = (logo.format ?? "").uppercased()
            let lowerURL = logo.url.lowercased()
            if format == "SVG" || lowerURL.hasSuffix(".svg") {
                continue
            }
            var score = 0
            if logo.inUse == true { score += 100 }
            if format == "PNG" || lowerURL.hasSuffix(".png") { score += 30 }
            else if format == "WEBP" || format == "JPEG" || format == "JPG" { score += 15 }
            if logo.feed == nil { score += 10 }
            if let w = logo.width, w >= 128, w <= 1024 { score += 10 }

            if score > (logoScoreMap[logo.channel] ?? -1) {
                logoScoreMap[logo.channel] = score
                logoMap[logo.channel] = logo.url
            }
        }

        // 3. Group valid streams by channel ID
        var streamsByChannel: [String: [StreamSource]] = [:]
        for (idx, stream) in apiStreams.enumerated() {
            guard let channelID = stream.channel, !channelID.isEmpty else { continue }
            let trimmedURL = stream.url.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmedURL.hasPrefix("http://") || trimmedURL.hasPrefix("https://") else { continue }

            let source = StreamSource(
                id: "\(channelID)_\(idx)",
                url: trimmedURL,
                title: stream.title,
                quality: stream.quality,
                userAgent: stream.userAgent,
                referrer: stream.referrer,
                labels: stream.labels ?? []
            )
            streamsByChannel[channelID, default: []].append(source)
        }

        // 4. Merge channels that have at least 1 stream (excluding NSFW)
        var channels: [TVChannel] = []
        channels.reserveCapacity(streamsByChannel.count)

        var countryCounts: [String: Int] = [:]
        var categoryCounts: [String: Int] = [:]

        var seenChannelIDs = Set<String>()
        for ch in apiChannels {
            if ch.isNsfw == true { continue }
            guard seenChannelIDs.insert(ch.id).inserted else { continue }
            guard var chStreams = streamsByChannel[ch.id], !chStreams.isEmpty else { continue }

            // Sort streams: non-geo-blocked first, HLS first, HTTPS first, highest resolution first
            chStreams.sort { lhs, rhs in
                if lhs.isGeoBlocked != rhs.isGeoBlocked { return !lhs.isGeoBlocked }
                if lhs.isHLS != rhs.isHLS { return lhs.isHLS }
                if lhs.qualityScore != rhs.qualityScore { return lhs.qualityScore > rhs.qualityScore }
                let lHttps = lhs.url.hasPrefix("https://")
                let rHttps = rhs.url.hasPrefix("https://")
                if lHttps != rHttps { return lHttps }
                return false
            }

            // Deduplicate identical URLs
            var seenURLs = Set<String>()
            let uniqueStreams = chStreams.filter { seenURLs.insert($0.url).inserted }

            let rawCode = (ch.country ?? "").uppercased()
            let code = rawCode.isEmpty ? "INT" : rawCode
            let apiCountry = countryMap[code]
            let countryEn = apiCountry?.name ?? code
            let countryAr = IPTVLocalization.countryNameAr(code: code, fallback: countryEn)
            let flag = apiCountry?.flag ?? IPTVLocalization.flagEmoji(for: code)

            let cats = (ch.categories?.isEmpty == false) ? (ch.categories ?? ["general"]) : ["general"]

            let tvChannel = TVChannel(
                id: ch.id,
                name: ch.name,
                altNames: ch.altNames ?? [],
                countryCode: code,
                countryNameAr: countryAr,
                countryNameEn: countryEn,
                countryFlag: flag,
                categories: cats,
                logoURL: logoMap[ch.id],
                streams: uniqueStreams,
                website: ch.website,
                isCustom: false
            )
            channels.append(tvChannel)

            countryCounts[code, default: 0] += 1
            for cat in cats {
                categoryCounts[cat.lowercased(), default: 0] += 1
            }
        }

        // Sort channels: Arab countries first (Iraq first), then alphabetical
        let arabOrder = Dictionary(
            uniqueKeysWithValues: IPTVLocalization.arabCountryCodes.enumerated().map { ($1, $0) }
        )

        channels.sort { lhs, rhs in
            let lBein = lhs.isBeINChannel
            let rBein = rhs.isBeINChannel
            if lBein != rBein { return lBein }
            let lArab = arabOrder[lhs.countryCode] ?? 999
            let rArab = arabOrder[rhs.countryCode] ?? 999
            if lArab != rArab { return lArab < rArab }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        // 5. Build Country Groups
        var countries: [CountryGroup] = countryCounts.map { code, count in
            let apiCountry = countryMap[code]
            let nameEn = apiCountry?.name ?? code
            let nameAr = IPTVLocalization.countryNameAr(code: code, fallback: nameEn)
            let flag = apiCountry?.flag ?? IPTVLocalization.flagEmoji(for: code)
            return CountryGroup(
                code: code,
                nameEn: nameEn,
                nameAr: nameAr,
                flag: flag,
                channelCount: count,
                isArab: IPTVLocalization.arabCountrySet.contains(code)
            )
        }

        countries.sort { lhs, rhs in
            let lArab = arabOrder[lhs.code] ?? 999
            let rArab = arabOrder[rhs.code] ?? 999
            if lArab != rArab { return lArab < rArab }
            if lhs.channelCount != rhs.channelCount { return lhs.channelCount > rhs.channelCount }
            return lhs.nameAr.localizedCompare(rhs.nameAr) == .orderedAscending
        }

        // 6. Build Category Groups
        var apiCatNames: [String: String] = [:]
        for cat in apiCategories {
            apiCatNames[cat.id.lowercased()] = cat.name
        }

        var categories: [CategoryGroup] = categoryCounts.compactMap { id, count in
            guard id != "xxx" else { return nil }
            return CategoryGroup(
                id: id,
                nameEn: apiCatNames[id] ?? id.capitalized,
                nameAr: IPTVLocalization.categoryNameAr(for: id),
                sfSymbol: IPTVLocalization.categorySymbol(for: id),
                channelCount: count
            )
        }
        categories.sort { $0.channelCount > $1.channelCount }

        return CachedCatalog(
            channels: channels,
            countries: countries,
            categories: categories,
            updatedAt: Date()
        )
    }

    // MARK: - Custom M3U / M3U8 Playlist Fetch & Parser

    func fetchM3UPlaylist(from urlString: String, playlistID: UUID) async throws -> [TVChannel] {
        let data = try await fetchData(from: urlString)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw IPTVServiceError.emptyPlaylist
        }

        let channels = Self.parseM3U(text: text, playlistID: playlistID)
        if channels.isEmpty {
            throw IPTVServiceError.emptyPlaylist
        }
        return channels
    }

    static func parseM3U(text: String, playlistID: UUID) -> [TVChannel] {
        let lines = text.components(separatedBy: .newlines)
        var results: [TVChannel] = []

        var currentName: String?
        var currentLogo: String?
        var currentGroup: String?
        var currentUserAgent: String?
        var currentReferrer: String?
        var index = 0

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }

            if line.hasPrefix("#EXTINF:") {
                currentLogo = extractAttribute("tvg-logo", from: line)
                currentGroup = extractAttribute("group-title", from: line)
                if let commaIndex = line.lastIndex(of: ",") {
                    let titlePart = String(line[line.index(after: commaIndex)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    currentName = titlePart.isEmpty ? (extractAttribute("tvg-name", from: line) ?? "قناة \(index + 1)") : titlePart
                } else {
                    currentName = extractAttribute("tvg-name", from: line) ?? "قناة \(index + 1)"
                }
            } else if line.hasPrefix("#EXTVLCOPT:http-user-agent=") {
                currentUserAgent = String(line.dropFirst("#EXTVLCOPT:http-user-agent=".count))
            } else if line.hasPrefix("#EXTVLCOPT:http-referrer=") {
                currentReferrer = String(line.dropFirst("#EXTVLCOPT:http-referrer=".count))
            } else if !line.hasPrefix("#") {
                if line.hasPrefix("http://") || line.hasPrefix("https://") {
                    index += 1
                    let name = currentName ?? "قناة \(index)"
                    let chID = "custom_\(playlistID.uuidString)_\(index)"
                    let source = StreamSource(
                        id: "\(chID)_src",
                        url: line,
                        title: name,
                        quality: nil,
                        userAgent: currentUserAgent,
                        referrer: currentReferrer,
                        labels: []
                    )
                    let groupCategory = (currentGroup?.isEmpty == false) ? [currentGroup!.lowercased()] : ["custom"]
                    let channel = TVChannel(
                        id: chID,
                        name: name,
                        altNames: [],
                        countryCode: "CUSTOM",
                        countryNameAr: currentGroup ?? "قائمة مخصصة",
                        countryNameEn: currentGroup ?? "Custom",
                        countryFlag: "📺",
                        categories: groupCategory,
                        logoURL: currentLogo,
                        streams: [source],
                        website: nil,
                        isCustom: true
                    )
                    results.append(channel)
                }
                currentName = nil
                currentLogo = nil
                currentGroup = nil
                currentUserAgent = nil
                currentReferrer = nil
            }
        }
        return results
    }

    private static func extractAttribute(_ key: String, from line: String) -> String? {
        let pattern = "\(key)=\""
        guard let startRange = line.range(of: pattern) else { return nil }
        let remainder = line[startRange.upperBound...]
        guard let endQuote = remainder.firstIndex(of: "\"") else { return nil }
        let value = String(remainder[..<endQuote]).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
