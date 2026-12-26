import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: ChannelStore
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                if !AppIntegrityGuard.verifyIntegrity() {
                    TamperBlockedView()
                } else {
                    ScrollView {
                        VStack(spacing: 22) {
                            brandingHeroCard
                            linksCardSection
                            recentlyWatchedSection
                            rightsFooterBadge
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 18)
                        .padding(.bottom, 34)
                    }
                }
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AppLogoBadge(size: 30)
                }
            }
        }
    }

    private var brandingHeroCard: some View {
        VStack(spacing: 16) {
            AppLogoBadge(size: 124, showGlow: true)

            VStack(spacing: 8) {
                Text(AppIntegrityGuard.appName)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.white)

                Text(AppIntegrityGuard.creditLine)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AlRayaTheme.gold)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(AlRayaTheme.surfaceElevated.opacity(0.9))
                    .overlay(
                        Capsule().stroke(AlRayaTheme.gold.opacity(0.45), lineWidth: 1)
                    )
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 18)
        .background(
            LinearGradient(
                colors: [
                    AlRayaTheme.surfaceElevated.opacity(0.92),
                    AlRayaTheme.surface
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Color.black.opacity(0.32), radius: 14, x: 0, y: 8)
    }

    private var linksCardSection: some View {
        VStack(spacing: 12) {
            // 1. Telegram Channel
            Button {
                if let url = AppIntegrityGuard.telegramURL {
                    openURL(url)
                }
            } label: {
                actionRowContent(
                    icon: "paperplane.fill",
                    iconBg: Color(red: 0.14, green: 0.62, blue: 0.94),
                    title: "قناة التليغرام",
                    subtitle: AppIntegrityGuard.telegramDisplay,
                    trailingIcon: "arrow.up.left.square.fill"
                )
            }
            .buttonStyle(.plain)

            // 2. Official Website
            Button {
                if let url = AppIntegrityGuard.websiteURL {
                    openURL(url)
                }
            } label: {
                actionRowContent(
                    icon: "globe",
                    iconBg: AlRayaTheme.navyBright,
                    title: "موقعنا",
                    subtitle: AppIntegrityGuard.websiteDisplay,
                    trailingIcon: "arrow.up.left.square.fill"
                )
            }
            .buttonStyle(.plain)

            // 3. Share App Link
            ShareLink(
                item: AppIntegrityGuard.shareURL,
                subject: Text(AppIntegrityGuard.appName),
                message: Text("\(AppIntegrityGuard.appName) - \(AppIntegrityGuard.creditLine)")
            ) {
                actionRowContent(
                    icon: "square.and.arrow.up.fill",
                    iconBg: Color(red: 0.15, green: 0.76, blue: 0.44),
                    title: "شارك التطبيق",
                    subtitle: "مشاركة التطبيق مع أصدقائك",
                    trailingIcon: "chevron.left"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var recentlyWatchedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AlRayaTheme.gold)
                    Text("شاهدته مؤخراً")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }

                Spacer()

                if !store.recentChannels.isEmpty {
                    Text("\(store.recentChannels.count) قناة")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AlRayaTheme.gold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AlRayaTheme.goldSoft)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 4)

            if store.recentChannels.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "tv")
                        .font(.system(size: 20))
                        .foregroundColor(AlRayaTheme.textSecondary)
                    Text("لم تشاهد أي قناة مؤخراً بعد، ستظهر آخر القنوات التي تشغلها هنا.")
                        .font(.system(size: 13))
                        .foregroundColor(AlRayaTheme.textSecondary)
                    Spacer()
                }
                .padding(16)
                .background(AlRayaTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AlRayaTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(store.recentChannels.prefix(15)) { channel in
                        ChannelRowView(
                            channel: channel,
                            isFavorite: store.isFavorite(channel),
                            onTap: { store.play(channel) },
                            onToggleFavorite: { store.toggleFavorite(channel) }
                        )
                    }
                }
            }
        }
    }

    private func actionRowContent(
        icon: String,
        iconBg: Color,
        title: String,
        subtitle: String,
        trailingIcon: String
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(iconBg.opacity(0.20))
                    .frame(width: 48, height: 48)
                    .overlay(
                        Circle().stroke(iconBg.opacity(0.55), lineWidth: 1)
                    )
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(iconBg)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(AlRayaTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: trailingIcon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(AlRayaTheme.navyBright)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(AlRayaTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var rightsFooterBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 14))
                .foregroundColor(AlRayaTheme.gold)
            Text(AppIntegrityGuard.copyrightLine)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AlRayaTheme.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(AlRayaTheme.surface.opacity(0.75))
        .overlay(
            Capsule().stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(Capsule())
        .padding(.top, 6)
    }
}
