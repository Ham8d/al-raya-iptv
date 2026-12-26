import Foundation
import SwiftUI
import UIKit

@MainActor
final class ChannelStore: ObservableObject {
    @Published var channels: [TVChannel] = []
    @Published var countries: [CountryGroup] = []
    @Published var categories: [CategoryGroup] = []
    @Published var customPlaylists: [CustomPlaylist] = []
    @Published var customChannelsByPlaylist: [UUID: [TVChannel]] = [:]

    // Live Admin Panel state
    @Published var remoteConfig: RemoteAppConfig = RemoteAppConfig()
    @Published var adminChannels: [TVChannel] = []
    @Published var featuredMatches: [RemoteFeaturedMatch] = []
    @Published var hiddenChannelIDs: Set<String> = []

    @Published private(set) var allAvailableChannels: [TVChannel] = []
    @Published private(set) var todChannels: [TVChannel] = []

    @Published var favoriteIDs: Set<String> = []
    @Published var recentIDs: [String] = []
    @Published var hideGeoBlocked: Bool = false {
        didSet {
            UserDefaults.standard.set(hideGeoBlocked, forKey: Keys.hideGeoBlocked)
            rebuildChannelLists()
        }
    }

    @Published var isLoading: Bool = false
    @Published var isRefreshing: Bool = false
    @Published var errorMessage: String?
    @Published var lastUpdated: Date?
    @Published var selectedChannel: TVChannel?

    private enum Keys {
        static let favorites = "alraya.favoriteIDs"
        static let recents = "alraya.recentIDs"
        static let hideGeoBlocked = "alraya.hideGeoBlocked"
        static let customPlaylists = "alraya.customPlaylists"
    }

    init() {
        loadUserPreferences()
        loadFromCacheIfAvailable()
        rebuildChannelLists()
    }

    // MARK: - Version Check for Remote Force Update

    var needsForceUpdate: Bool {
        guard remoteConfig.forceUpdate else { return false }
        let target = remoteConfig.minAppVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        if target.isEmpty { return true }
        let current = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
        return current.compare(target, options: .numeric) != .orderedDescending
    }

    // MARK: - Indexed & Prioritized Collections

    var allCustomChannels: [TVChannel] {
        customPlaylists.flatMap { customChannelsByPlaylist[$0.id] ?? [] }
    }

    private func rebuildChannelLists() {
        let baseWorld = remoteConfig.hideIptvOrg
            ? []
            : channels.filter { !hiddenChannelIDs.contains($0.id) }

        let combined = adminChannels + allCustomChannels + baseWorld
        let filtered = hideGeoBlocked ? combined.filter { !$0.isAllGeoBlocked } : combined

        var adminBein: [TVChannel] = []
        var otherBein: [TVChannel] = []
        var adminOthers: [TVChannel] = []
        var worldOthers: [TVChannel] = []

        for ch in filtered {
            let isAdmin = ch.id.hasPrefix("bein_admin_") || ch.id.hasPrefix("admin_")
            if ch.isBeINChannel {
                if isAdmin {
                    adminBein.append(ch)
                } else {
                    otherBein.append(ch)
                }
            } else if isAdmin {
                adminOthers.append(ch)
            } else {
                worldOthers.append(ch)
            }
        }

        otherBein.sort { lhs, rhs in
            let lArab = IPTVLocalization.arabCountrySet.contains(lhs.countryCode)
            let rArab = IPTVLocalization.arabCountrySet.contains(rhs.countryCode)
            if lArab != rArab { return lArab }
            let lSports = lhs.categories.contains { $0.lowercased() == "sports" }
            let rSports = rhs.categories.contains { $0.lowercased() == "sports" }
            if lSports != rSports { return lSports }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        let allBein = adminBein + otherBein
        self.todChannels = allBein
        self.allAvailableChannels = allBein + adminOthers + worldOthers
    }

    var favoriteChannels: [TVChannel] {
        let lookup = Dictionary(
            allAvailableChannels.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return favoriteIDs.compactMap { lookup[$0] }
            .sorted { lhs, rhs in
                if lhs.isBeINChannel != rhs.isBeINChannel { return lhs.isBeINChannel }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    var recentChannels: [TVChannel] {
        let lookup = Dictionary(
            allAvailableChannels.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return recentIDs.compactMap { lookup[$0] }
    }

    // MARK: - Loading & Refreshing

    func loadInitialDataIfNeeded() async {
        await refreshAdminFeed()
        if channels.isEmpty {
            await refreshCatalog(forceShowSpinner: true)
        } else if let last = lastUpdated, Date().timeIntervalSince(last) > 6 * 3600 {
            await refreshCatalog(forceShowSpinner: false)
        }
        await reloadAllCustomPlaylists()
    }

    func refreshAdminFeed() async {
        let model = UIDevice.current.model
        guard let feed = await IPTVService.shared.fetchAdminFeed(deviceModel: model) else { return }
        if let cfg = feed.config {
            self.remoteConfig = cfg
        }
        if let remoteChannels = feed.channels {
            self.adminChannels = remoteChannels.map { $0.toTVChannel() }
        }
        if let remoteMatches = feed.matches {
            self.featuredMatches = remoteMatches
        }
        if let hidden = feed.hiddenChannelIds {
            self.hiddenChannelIDs = Set(hidden)
        }
        rebuildChannelLists()
    }

    func refreshCatalog(forceShowSpinner: Bool = false) async {
        if isLoading || isRefreshing { return }
        errorMessage = nil
        if forceShowSpinner || channels.isEmpty {
            isLoading = true
        } else {
            isRefreshing = true
        }

        await refreshAdminFeed()

        do {
            let catalog = try await IPTVService.shared.fetchWorldCatalog()
            self.channels = catalog.channels
            self.countries = catalog.countries
            self.categories = catalog.categories
            self.lastUpdated = catalog.updatedAt
            rebuildChannelLists()
            IPTVService.shared.saveCachedCatalog(catalog)
        } catch {
            if channels.isEmpty && adminChannels.isEmpty {
                self.errorMessage = error.localizedDescription
            }
        }

        isLoading = false
        isRefreshing = false
    }

    func clearCacheAndReload() async {
        IPTVService.shared.clearCache()
        channels = []
        countries = []
        categories = []
        lastUpdated = nil
        rebuildChannelLists()
        await refreshCatalog(forceShowSpinner: true)
    }

    // MARK: - Custom M3U Playlists

    func addCustomPlaylist(name: String, urlString: String) async throws {
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty, URL(string: trimmedURL) != nil else {
            throw IPTVServiceError.invalidURL
        }

        let newID = UUID()
        let parsedChannels = try await IPTVService.shared.fetchM3UPlaylist(from: trimmedURL, playlistID: newID)

        let playlist = CustomPlaylist(
            id: newID,
            name: trimmedName.isEmpty ? "قائمة مخصصة" : trimmedName,
            url: trimmedURL,
            channelCount: parsedChannels.count,
            addedAt: Date()
        )
        customPlaylists.insert(playlist, at: 0)
        customChannelsByPlaylist[newID] = parsedChannels
        rebuildChannelLists()
        saveCustomPlaylists()
    }

    func removeCustomPlaylist(_ playlist: CustomPlaylist) {
        customPlaylists.removeAll { $0.id == playlist.id }
        customChannelsByPlaylist.removeValue(forKey: playlist.id)
        rebuildChannelLists()
        saveCustomPlaylists()
    }

    func reloadAllCustomPlaylists() async {
        for idx in customPlaylists.indices {
            let playlist = customPlaylists[idx]
            if let fetched = try? await IPTVService.shared.fetchM3UPlaylist(from: playlist.url, playlistID: playlist.id) {
                customChannelsByPlaylist[playlist.id] = fetched
                customPlaylists[idx].channelCount = fetched.count
            }
        }
        rebuildChannelLists()
        saveCustomPlaylists()
    }

    // MARK: - Playback, Favorites & Recents

    func play(_ channel: TVChannel) {
        selectedChannel = channel
        recordRecent(channel.id)
        let model = UIDevice.current.model
        let chName = channel.name
        Task {
            await IPTVService.shared.sendHeartbeat(lastChannel: chName, deviceModel: model)
        }
    }

    func playMatch(_ match: RemoteFeaturedMatch) {
        let ch = match.toTVChannel()
        selectedChannel = ch
        let model = UIDevice.current.model
        let label = "\(match.homeTeam) × \(match.awayTeam)"
        Task {
            await IPTVService.shared.sendHeartbeat(lastChannel: label, deviceModel: model)
        }
    }

    func isFavorite(_ channel: TVChannel) -> Bool {
        favoriteIDs.contains(channel.id)
    }

    func toggleFavorite(_ channel: TVChannel) {
        if favoriteIDs.contains(channel.id) {
            favoriteIDs.remove(channel.id)
        } else {
            favoriteIDs.insert(channel.id)
        }
        UserDefaults.standard.set(Array(favoriteIDs), forKey: Keys.favorites)
    }

    func recordRecent(_ channelID: String) {
        recentIDs.removeAll { $0 == channelID }
        recentIDs.insert(channelID, at: 0)
        if recentIDs.count > 25 {
            recentIDs = Array(recentIDs.prefix(25))
        }
        UserDefaults.standard.set(recentIDs, forKey: Keys.recents)
    }

    // MARK: - Filtering Helpers

    func channels(forCountryCode code: String) -> [TVChannel] {
        allAvailableChannels.filter { $0.countryCode == code }
    }

    func channels(forCategoryID categoryID: String) -> [TVChannel] {
        let lower = categoryID.lowercased()
        return allAvailableChannels.filter { ch in
            ch.categories.contains { $0.lowercased() == lower }
        }
    }

    func relatedChannels(for channel: TVChannel, limit: Int = 30) -> [TVChannel] {
        var result: [TVChannel] = []
        var seen = Set<String>([channel.id])

        // 1. Always prioritize beIN channels first
        for ch in todChannels {
            if seen.insert(ch.id).inserted {
                result.append(ch)
                if result.count >= limit { return result }
            }
        }

        // 2. Same country channels
        for ch in allAvailableChannels where ch.countryCode == channel.countryCode {
            if seen.insert(ch.id).inserted {
                result.append(ch)
                if result.count >= limit { return result }
            }
        }

        // 3. Same category channels
        for ch in allAvailableChannels where ch.primaryCategoryID == channel.primaryCategoryID {
            if seen.insert(ch.id).inserted {
                result.append(ch)
                if result.count >= limit { return result }
            }
        }

        return result
    }

    // MARK: - Persistence

    private func loadUserPreferences() {
        if let savedFavs = UserDefaults.standard.array(forKey: Keys.favorites) as? [String] {
            favoriteIDs = Set(savedFavs)
        }
        if let savedRecents = UserDefaults.standard.array(forKey: Keys.recents) as? [String] {
            recentIDs = savedRecents
        }
        hideGeoBlocked = UserDefaults.standard.bool(forKey: Keys.hideGeoBlocked)
        if let data = UserDefaults.standard.data(forKey: Keys.customPlaylists),
           let decoded = try? JSONDecoder().decode([CustomPlaylist].self, from: data) {
            customPlaylists = decoded
        }
    }

    private func saveCustomPlaylists() {
        if let data = try? JSONEncoder().encode(customPlaylists) {
            UserDefaults.standard.set(data, forKey: Keys.customPlaylists)
        }
    }

    private func loadFromCacheIfAvailable() {
        if let cached = IPTVService.shared.loadCachedCatalog() {
            self.channels = cached.channels
            self.countries = cached.countries
            self.categories = cached.categories
            self.lastUpdated = cached.updatedAt
        }
    }
}
