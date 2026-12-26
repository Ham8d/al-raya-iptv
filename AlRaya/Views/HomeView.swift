import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var searchText: String = ""
    @State private var selectedCountryCode: String? = nil
    @State private var selectedCategoryID: String? = nil
    @State private var displayLimit: Int = 80
    @State private var showSettings: Bool = false

    private var filteredChannels: [TVChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.allAvailableChannels.filter { ch in
            if let code = selectedCountryCode, ch.countryCode != code {
                return false
            }
            if let cat = selectedCategoryID,
               !ch.categories.contains(where: { $0.lowercased() == cat }) {
                return false
            }
            if query.isEmpty { return true }
            return ch.matches(query: query)
        }
    }

    private var displayedChannels: [TVChannel] {
        Array(filteredChannels.prefix(displayLimit))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.background.ignoresSafeArea()

                if store.isLoading && store.channels.isEmpty {
                    loadingStateView
                } else if let err = store.errorMessage, store.channels.isEmpty {
                    EmptyStateView(
                        icon: "wifi.exclamationmark",
                        title: "تعذر الاتصال بـ iptv-org",
                        subtitle: err,
                        actionTitle: "إعادة المحاولة"
                    ) {
                        Task { await store.refreshCatalog(forceShowSpinner: true) }
                    }
                } else {
                    mainScrollContent
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(store)
            }
            .onChange(of: searchText) { _ in displayLimit = 80 }
            .onChange(of: selectedCountryCode) { _ in displayLimit = 80 }
            .onChange(of: selectedCategoryID) { _ in displayLimit = 80 }
        }
    }

    private var loadingStateView: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AlRayaTheme.goldSoft)
                    .frame(width: 84, height: 84)
                Image(systemName: "flag.fill")
                    .font(.system(size: 36))
                    .foregroundColor(AlRayaTheme.gold)
            }

            Text("الراية")
                .font(.system(size: 28, weight: .heavy))
                .foregroundColor(.white)

            ProgressView()
                .tint(AlRayaTheme.gold)
                .scaleEffect(1.2)

            Text("جاري تحميل قنوات العالم من iptv-org...")
                .font(.system(size: 14))
                .foregroundColor(AlRayaTheme.textSecondary)
        }
    }

    private var mainScrollContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                headerBanner

                SearchBarView(
                    text: $searchText,
                    placeholder: "ابحث عن أي قناة أو دولة في العالم..."
                )

                if searchText.isEmpty && selectedCountryCode == nil && selectedCategoryID == nil && !store.recentChannels.isEmpty {
                    recentChannelsShelf
                }

                quickCountriesStrip
                quickCategoriesStrip

                HStack {
                    Text(sectionTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    Spacer()

                    Text("\(filteredChannels.count) قناة")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AlRayaTheme.gold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AlRayaTheme.goldSoft)
                        .clipShape(Capsule())
                }

                if displayedChannels.isEmpty {
                    EmptyStateView(
                        icon: "tv.slash",
                        title: "لا توجد قنوات مطابقة",
                        subtitle: "جرّب مسح الفلاتر أو البحث باسم آخر.",
                        actionTitle: "إعادة ضبط الفلاتر"
                    ) {
                        searchText = ""
                        selectedCountryCode = nil
                        selectedCategoryID = nil
                    }
                } else {
                    ForEach(displayedChannels) { channel in
                        ChannelRowView(
                            channel: channel,
                            isFavorite: store.isFavorite(channel),
                            onTap: { store.play(channel) },
                            onToggleFavorite: { store.toggleFavorite(channel) }
                        )
                        .onAppear {
                            if channel.id == displayedChannels.last?.id && displayedChannels.count < filteredChannels.count {
                                displayLimit += 80
                            }
                        }
                    }

                    if displayedChannels.count < filteredChannels.count {
                        Button {
                            displayLimit += 100
                        } label: {
                            Text("عرض المزيد (\(filteredChannels.count - displayedChannels.count) قناة)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(AlRayaTheme.gold)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity)
                                .background(AlRayaTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .refreshable {
            await store.refreshCatalog(forceShowSpinner: false)
        }
    }

    private var headerBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AlRayaTheme.goldSoft)
                    .frame(width: 46, height: 46)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AlRayaTheme.gold.opacity(0.45), lineWidth: 1)
                    )
                Image(systemName: "play.tv.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(AlRayaTheme.gold)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("الراية")
                        .font(.system(size: 23, weight: .heavy))
                        .foregroundColor(.white)
                    LiveBadge()
                }
                Text("بث مباشر من iptv-org • \(store.allAvailableChannels.count) قناة")
                    .font(.system(size: 12))
                    .foregroundColor(AlRayaTheme.textSecondary)
            }

            Spacer()

            Button {
                Task { await store.refreshCatalog(forceShowSpinner: false) }
            } label: {
                Group {
                    if store.isRefreshing {
                        ProgressView()
                            .tint(AlRayaTheme.gold)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 38, height: 38)
                .background(AlRayaTheme.surface)
                .overlay(Circle().stroke(AlRayaTheme.border, lineWidth: 1))
                .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AlRayaTheme.gold)
                    .frame(width: 38, height: 38)
                    .background(AlRayaTheme.surface)
                    .overlay(Circle().stroke(AlRayaTheme.border, lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var recentChannelsShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("شاهدته مؤخراً")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(store.recentChannels.prefix(10)) { channel in
                        Button {
                            store.play(channel)
                        } label: {
                            VStack(spacing: 8) {
                                ChannelLogoView(urlString: channel.logoURL, fallbackText: channel.name, size: 54)
                                Text(channel.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .frame(width: 82)
                            }
                            .padding(10)
                            .background(AlRayaTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(AlRayaTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var quickCountriesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                countryPill(flag: "🌍", title: "كل العالم", isSelected: selectedCountryCode == nil) {
                    selectedCountryCode = nil
                }

                ForEach(store.featuredCountries) { country in
                    countryPill(
                        flag: country.flag,
                        title: country.nameAr,
                        isSelected: selectedCountryCode == country.code
                    ) {
                        selectedCountryCode = (selectedCountryCode == country.code) ? nil : country.code
                    }
                }
            }
        }
    }

    private var quickCategoriesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryPill(title: "كل التصنيفات", icon: "square.grid.2x2.fill", isSelected: selectedCategoryID == nil) {
                    selectedCategoryID = nil
                }

                ForEach(store.categories.prefix(14)) { cat in
                    categoryPill(
                        title: cat.nameAr,
                        icon: cat.sfSymbol,
                        isSelected: selectedCategoryID == cat.id
                    ) {
                        selectedCategoryID = (selectedCategoryID == cat.id) ? nil : cat.id
                    }
                }
            }
        }
    }

    private func countryPill(flag: String, title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(flag)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .bold : .medium))
            }
            .foregroundColor(isSelected ? .black : .white)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(isSelected ? AlRayaTheme.gold : AlRayaTheme.surface)
            .overlay(
                Capsule().stroke(isSelected ? AlRayaTheme.gold : AlRayaTheme.border, lineWidth: 1)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func categoryPill(title: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
            }
            .foregroundColor(isSelected ? AlRayaTheme.gold : AlRayaTheme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? AlRayaTheme.goldSoft : AlRayaTheme.surface.opacity(0.85))
            .overlay(
                Capsule().stroke(isSelected ? AlRayaTheme.gold.opacity(0.7) : AlRayaTheme.border, lineWidth: 1)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var sectionTitle: String {
        if !searchText.isEmpty {
            return "نتائج البحث"
        }
        var parts: [String] = []
        if let code = selectedCountryCode,
           let country = store.countries.first(where: { $0.code == code }) {
            parts.append("\(country.flag) \(country.nameAr)")
        }
        if let catID = selectedCategoryID {
            parts.append(IPTVLocalization.categoryNameAr(for: catID))
        }
        return parts.isEmpty ? "جميع القنوات" : parts.joined(separator: " • ")
    }
}
