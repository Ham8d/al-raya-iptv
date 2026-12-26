import Foundation
import SwiftUI

@MainActor
final class ChannelStore: ObservableObject {
    @Published var channels: [TVChannel] = []
    @Published var countries: [CountryGroup] = []
    @Published var categories: [CategoryGroup] = []
    @Published var customPlaylists: [CustomPlaylist] = []
    @Published var customChannelsByPlaylist: [UUID: [TVChannel]] = [:]

    @Published var favoriteIDs: Set<String> = []
    @Published var recentIDs: [String] = []
    @Published var hideGeoBlocked: Bool = false {
        didSet {
            UserDefaults.standard.set(hideGeoBlocked, forKey: Keys.hideGeoBlocked)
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
    }

    // MARK: - Computed Collections

    var allCustomChannels: [TVChannel] {
        customPlaylists.flatMap { customChannelsByPlaylist[$0.id] ?? [] }
    }

    var allAvailableChannels: [TVChannel] {
        let combined = allCustomChannels + channels
        if hideGeoBlocked {
            return combined.filter { !$0.isAllGeoBlocked }
        }
        return combined
    }

    var favoriteChannels: [TVChannel] {
        let lookup = Dictionary(
            allAvailableChannels.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return favoriteIDs.compactMap { lookup[$0] }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var recentChannels: [TVChannel] {
        let lookup = Dictionary(
            allAvailableChannels.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return recentIDs.compactMap { lookup[$0] }
    }

    var featuredCountries: [CountryGroup] {
        let arab = countries.filter { $0.isArab }
        if !arab.isEmpty {
            return Array(arab.prefix(14))
        }
        return Array(countries.prefix(12))
    }

    var todChannels: [TVChannel] {
        allAvailableChannels
            .filter { $0.isBeINChannel }
            .sorted { lhs, rhs in
                let lArab = IPTVLocalization.arabCountrySet.contains(lhs.countryCode)
                let rArab = IPTVLocalization.arabCountrySet.contains(rhs.countryCode)
                if lArab != rArab { return lArab }
                let lSports = lhs.categories.contains { $0.lowercased() == "sports" }
                let rSports = rhs.categories.contains { $0.lowercased() == "sports" }
                if lSports != rSports { return lSports }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    // MARK: - Loading & Refreshing

    func loadInitialDataIfNeeded() async {
        if channels.isEmpty {
            await refreshCatalog(forceShowSpinner: true)
        } else if let last = lastUpdated, Date().timeIntervalSince(last) > 6 * 3600 {
            await refreshCatalog(forceShowSpinner: false)
        }
        await reloadAllCustomPlaylists()
    }

    func refreshCatalog(forceShowSpinner: Bool = false) async {
        if isLoading || isRefreshing { return }
        errorMessage = nil
        if forceShowSpinner || channels.isEmpty {
            isLoading = true
        } else {
            isRefreshing = true
        }

        do {
            let catalog = try await IPTVService.shared.fetchWorldCatalog()
            self.channels = catalog.channels
            self.countries = catalog.countries
            self.categories = catalog.categories
            self.lastUpdated = catalog.updatedAt
            IPTVService.shared.saveCachedCatalog(catalog)
        } catch {
            if channels.isEmpty {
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
        saveCustomPlaylists()
    }

    func removeCustomPlaylist(_ playlist: CustomPlaylist) {
        customPlaylists.removeAll { $0.id == playlist.id }
        customChannelsByPlaylist.removeValue(forKey: playlist.id)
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
        saveCustomPlaylists()
    }

    // MARK: - Playback, Favorites & Recents

    func play(_ channel: TVChannel) {
        selectedChannel = channel
        recordRecent(channel.id)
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

    func relatedChannels(for channel: TVChannel, limit: Int = 24) -> [TVChannel] {
        let sameCountry = allAvailableChannels.filter {
            $0.id != channel.id && $0.countryCode == channel.countryCode
        }
        if sameCountry.count >= 6 {
            return Array(sameCountry.prefix(limit))
        }
        let sameCategory = allAvailableChannels.filter {
            $0.id != channel.id && $0.primaryCategoryID == channel.primaryCategoryID
        }
        return Array((sameCountry + sameCategory).prefix(limit))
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
