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
                            groupedLinksCard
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
            AppLogoBadge(size: 118, showGlow: true)

            VStack(spacing: 8) {
                Text(AppIntegrityGuard.appName)
                    .font(.system(size: 25, weight: .heavy))
                    .foregroundColor(.white)

                Text(AppIntegrityGuard.creditLine)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(AlRayaTheme.gold)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(AlRayaTheme.surfaceElevated.opacity(0.75))
                    .overlay(
                        Capsule().stroke(AlRayaTheme.gold.opacity(0.35), lineWidth: 1)
                    )
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 18)
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// Style A — Quiet Luxury iOS 18 Grouped List Container
    private var groupedLinksCard: some View {
        VStack(spacing: 0) {
            // 1. Recently Watched -> dedicated page
            NavigationLink {
                RecentlyWatchedView()
            } label: {
                groupedRow(
                    icon: "clock.arrow.circlepath",
                    iconBg: Color(red: 0.851, green: 0.608, blue: 0.118),
                    title: "المشاهدة مؤخراً",
                    badgeCount: store.recentChannels.count
                )
            }
            .buttonStyle(.plain)

            quietDivider

            // 2. Telegram Channel (title only)
            Button {
                if let url = AppIntegrityGuard.telegramURL {
                    openURL(url)
                }
            } label: {
                groupedRow(
                    icon: "paperplane.fill",
                    iconBg: Color(red: 0.133, green: 0.620, blue: 0.851),
                    title: "قناة التليغرام"
                )
            }
            .buttonStyle(.plain)

            quietDivider

            // 3. Official Website (title only)
            Button {
                if let url = AppIntegrityGuard.websiteURL {
                    openURL(url)
                }
            } label: {
                groupedRow(
                    icon: "globe",
                    iconBg: AlRayaTheme.navyBright,
                    title: "موقعنا"
                )
            }
            .buttonStyle(.plain)

            quietDivider

            // 4. Share App Link
            ShareLink(
                item: AppIntegrityGuard.shareURL,
                subject: Text(AppIntegrityGuard.appName),
                message: Text("\(AppIntegrityGuard.appName) - \(AppIntegrityGuard.creditLine)")
            ) {
                groupedRow(
                    icon: "square.and.arrow.up.fill",
                    iconBg: Color(red: 0.086, green: 0.639, blue: 0.290),
                    title: "شارك التطبيق"
                )
            }
            .buttonStyle(.plain)
        }
        .background(AlRayaTheme.surface.opacity(0.84))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var quietDivider: some View {
        Rectangle()
            .fill(AlRayaTheme.divider)
            .frame(height: 1)
            .padding(.leading, 62)
    }

    private func groupedRow(
        icon: String,
        iconBg: Color,
        title: String,
        badgeCount: Int? = nil
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(iconBg)
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
            }

            Text(title)
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundColor(.white)

            Spacer()

            if let count = badgeCount, count > 0 {
                Text("\(count)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(AlRayaTheme.textSecondary)
            }

            Image(systemName: "chevron.left")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.45))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    private var rightsFooterBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 13))
                .foregroundColor(AlRayaTheme.gold)
            Text(AppIntegrityGuard.copyrightLine)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AlRayaTheme.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            Capsule().stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(Capsule())
        .padding(.top, 4)
    }
}

/// Dedicated page opened from the "المشاهدة مؤخراً" button inside Settings.
struct RecentlyWatchedView: View {
    @EnvironmentObject private var store: ChannelStore

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 10) {
                    if store.recentChannels.isEmpty {
                        EmptyStateView(
                            icon: "clock",
                            title: "لا توجد قنوات شاهدتها مؤخراً",
                            subtitle: "ستظهر هنا آخر القنوات التي قمت بتشغيلها تلقائياً."
                        )
                    } else {
                        ForEach(store.recentChannels) { channel in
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
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle("المشاهدة مؤخراً")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                AppLogoBadge(size: 28)
            }
        }
    }
}
