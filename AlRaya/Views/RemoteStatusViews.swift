import SwiftUI

/// Maintenance lock screen triggered remotely from the Al-Raya Admin Panel.
struct MaintenanceOverlayView: View {
    @Environment(\.openURL) private var openURL
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 20) {
                AppLogoBadge(size: 110, showGlow: true)

                Text(AppIntegrityGuard.appName)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.white)

                VStack(spacing: 10) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 32))
                        .foregroundColor(AlRayaTheme.gold)

                    Text("التطبيق قيد الصيانة")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)

                    Text(message.isEmpty ? "التطبيق تحت الصيانة حالياً لتحديث البثوث، يرجى المحاولة بعد قليل." : message)
                        .font(.system(size: 14))
                        .foregroundColor(AlRayaTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .background(AlRayaTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AlRayaTheme.border, lineWidth: 1.2)
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    Button {
                        if let url = AppIntegrityGuard.telegramURL {
                            openURL(url)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 17, weight: .bold))
                            Text("قناة التليغرام")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(red: 0.14, green: 0.62, blue: 0.94))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button(action: onRetry) {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 15, weight: .bold))
                            Text("إعادة التحقق")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(AlRayaTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AlRayaTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)

                Text(AppIntegrityGuard.creditLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AlRayaTheme.gold.opacity(0.9))
                    .padding(.top, 6)
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// Force update prompt controlled remotely from the Admin Panel.
struct ForceUpdateOverlayView: View {
    @Environment(\.openURL) private var openURL
    let message: String
    let updateURLString: String
    var onRetry: (() -> Void)? = nil

    private var resolvedUpdateURL: URL? {
        let trimmed = updateURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let url = URL(string: trimmed) {
            return url
        }
        return AppIntegrityGuard.telegramURL
    }

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 20) {
                AppLogoBadge(size: 110, showGlow: true)

                Text(AppIntegrityGuard.appName)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.white)

                VStack(spacing: 12) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(AlRayaTheme.gold)

                    Text("تحديث إجباري متوفر")
                        .font(.system(size: 21, weight: .heavy))
                        .foregroundColor(.white)

                    Text(message.isEmpty ? "يتوفر إصدار جديد من تطبيق الراية، يرجى التحديث للمتابعة." : message)
                        .font(.system(size: 14))
                        .foregroundColor(AlRayaTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .background(AlRayaTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AlRayaTheme.border, lineWidth: 1.2)
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    if let url = resolvedUpdateURL {
                        Button {
                            openURL(url)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.down.to.line")
                                    .font(.system(size: 16, weight: .bold))
                                Text("تحميل التحديث الآن")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(AlRayaTheme.gold)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if let onRetry = onRetry {
                        Button(action: onRetry) {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 14, weight: .bold))
                                Text("إعادة التحقق")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(AlRayaTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(AlRayaTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 24)

                Text(AppIntegrityGuard.creditLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AlRayaTheme.gold.opacity(0.9))
                    .padding(.top, 4)
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// Announcement banner displayed at the top of HomeView when enabled in Admin Panel.
struct AnnouncementBannerCard: View {
    @Environment(\.openURL) private var openURL
    let text: String
    let link: String

    var body: some View {
        Button {
            if let url = URL(string: link), !link.isEmpty {
                openURL(url)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "megaphone.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(AlRayaTheme.gold)

                Text(text)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if !link.isEmpty {
                    Image(systemName: "arrow.up.left")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(AlRayaTheme.gold)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: [AlRayaTheme.surfaceElevated, AlRayaTheme.surface],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AlRayaTheme.gold.opacity(0.65), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// Horizontal shelf of Today's Matches managed live from the Admin Panel.
struct FeaturedMatchesShelf: View {
    let matches: [RemoteFeaturedMatch]
    let onSelectMatch: (RemoteFeaturedMatch) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "sportscourt.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AlRayaTheme.gold)
                    Text("مباريات اليوم")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
                Spacer()
                Text("\(matches.count) مباراة")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AlRayaTheme.gold)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(AlRayaTheme.goldSoft)
                    .clipShape(Capsule())
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(matches) { match in
                        Button {
                            onSelectMatch(match)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(match.league.isEmpty ? "مباراة اليوم" : match.league)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(AlRayaTheme.textSecondary)
                                        .lineLimit(1)
                                    Spacer()
                                    if match.isLive {
                                        LiveBadge()
                                    } else {
                                        Text(match.statusLabelAr)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(AlRayaTheme.gold)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(AlRayaTheme.goldSoft)
                                            .clipShape(Capsule())
                                    }
                                }

                                Text("\(match.homeTeam)  ×  \(match.awayTeam)")
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundColor(.white)
                                    .lineLimit(1)

                                HStack(spacing: 6) {
                                    Image(systemName: "clock.fill")
                                        .font(.system(size: 10))
                                        .foregroundColor(AlRayaTheme.gold)
                                    Text(match.kickoffTime)
                                        .font(.system(size: 11.5))
                                        .foregroundColor(AlRayaTheme.textSecondary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(match.channelName)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(AlRayaTheme.navyBright)
                                        .lineLimit(1)
                                }
                            }
                            .padding(13)
                            .frame(width: 268)
                            .background(AlRayaTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(match.isLive ? AlRayaTheme.liveRed.opacity(0.55) : AlRayaTheme.border, lineWidth: 1.1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
