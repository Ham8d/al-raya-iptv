import SwiftUI

/// Prominent navy-and-gold banner card that navigates to the TOD (beIN) section.
struct TODSectionBannerCard: View {
    let channelCount: Int

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.36, green: 0.14, blue: 0.68),
                                Color(red: 0.14, green: 0.25, blue: 0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 60, height: 60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(AlRayaTheme.gold.opacity(0.65), lineWidth: 1.2)
                    )

                Text("TOD")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("قسم TOD")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(.white)

                    Text("beIN")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(red: 0.42, green: 0.18, blue: 0.78))
                        .clipShape(Capsule())
                }

                Text("جميع قنوات beIN المتوفرة في التطبيق • \(channelCount) قناة")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(AlRayaTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.left")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(AlRayaTheme.gold)
                .frame(width: 30, height: 30)
                .background(AlRayaTheme.surfaceElevated)
                .clipShape(Circle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.16, blue: 0.42),
                    AlRayaTheme.surface
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [AlRayaTheme.gold.opacity(0.65), AlRayaTheme.navyBright.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 5)
    }
}

/// Dedicated TOD section screen listing all beIN channels available in the app.
struct TODView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var searchText: String = ""

    private var filteredChannels: [TVChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return store.todChannels }
        return store.todChannels.filter { $0.matches(query: query) }
    }

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 14) {
                    todHeaderHero

                    SearchBarView(text: $searchText, placeholder: "ابحث داخل قنوات beIN...")

                    HStack {
                        Text("قنوات beIN المتوفرة")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(filteredChannels.count) قناة")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AlRayaTheme.gold)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(AlRayaTheme.goldSoft)
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 4)

                    if filteredChannels.isEmpty {
                        EmptyStateView(
                            icon: "sportscourt.fill",
                            title: "لا توجد قنوات beIN حالياً",
                            subtitle: searchText.isEmpty
                                ? "اسحب للأسفل لتحديث قائمة القنوات من الخادم."
                                : "لا توجد قناة مطابقة لبحثك داخل قسم TOD.",
                            actionTitle: searchText.isEmpty ? "تحديث القنوات" : "مسح البحث"
                        ) {
                            if searchText.isEmpty {
                                Task { await store.refreshCatalog(forceShowSpinner: false) }
                            } else {
                                searchText = ""
                            }
                        }
                    } else {
                        ForEach(filteredChannels) { channel in
                            ChannelRowView(
                                channel: channel,
                                isFavorite: store.isFavorite(channel),
                                onTap: { store.play(channel) },
                                onToggleFavorite: { store.toggleFavorite(channel) }
                            )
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
        .navigationTitle("TOD")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                AppLogoBadge(size: 28)
            }
        }
    }

    private var todHeaderHero: some View {
        HStack(spacing: 14) {
            AppLogoBadge(size: 56, showGlow: true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("TOD")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.white)

                    Text("beIN")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Color(red: 0.42, green: 0.18, blue: 0.78))
                        .clipShape(Capsule())

                    LiveBadge()
                }

                Text("باقة قنوات beIN المتوفرة في \(AppIntegrityGuard.appName)")
                    .font(.system(size: 13))
                    .foregroundColor(AlRayaTheme.textSecondary)
            }

            Spacer()
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.11, green: 0.17, blue: 0.45),
                    AlRayaTheme.surface
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
