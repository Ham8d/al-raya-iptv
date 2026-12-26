import SwiftUI

enum AlRayaTheme {
    // Deep Royal Navy Palette (كحلي ملكي متناسق مع شعار الراية)
    static let background = Color(red: 0.020, green: 0.055, blue: 0.165)       // #050E2A
    static let surface = Color(red: 0.043, green: 0.106, blue: 0.271)          // #0B1B45
    static let surfaceElevated = Color(red: 0.071, green: 0.161, blue: 0.388)  // #122963
    static let navyBright = Color(red: 0.231, green: 0.510, blue: 0.961)       // #3B82F6
    static let navySoft = Color(red: 0.231, green: 0.510, blue: 0.961).opacity(0.18)
    static let gold = Color(red: 0.961, green: 0.773, blue: 0.259)             // #F5C542
    static let goldSoft = Color(red: 0.961, green: 0.773, blue: 0.259).opacity(0.16)
    static let liveRed = Color(red: 0.937, green: 0.267, blue: 0.267)          // #EF4444
    static let textPrimary = Color.white
    static let textSecondary = Color(red: 0.68, green: 0.76, blue: 0.92)
    static let border = Color(red: 0.38, green: 0.60, blue: 1.0).opacity(0.20)

    static let backgroundGradient = LinearGradient(
        colors: [
            Color(red: 0.031, green: 0.082, blue: 0.235),
            Color(red: 0.016, green: 0.043, blue: 0.135)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Reusable circular brand logo displayed across all screens of Al-Raya.
struct AppLogoBadge: View {
    var size: CGFloat = 38
    var showGlow: Bool = false

    var body: some View {
        Image("AppLogo")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [AlRayaTheme.navyBright, AlRayaTheme.gold.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: size >= 80 ? 3 : 1.5
                    )
            )
            .shadow(
                color: showGlow ? AlRayaTheme.navyBright.opacity(0.45) : Color.black.opacity(0.35),
                radius: showGlow ? 14 : 4,
                x: 0,
                y: showGlow ? 6 : 2
            )
    }
}

struct ChannelLogoView: View {
    let urlString: String?
    let fallbackText: String
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AlRayaTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AlRayaTheme.border, lineWidth: 1)
                )

            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                    case .empty:
                        ProgressView()
                            .tint(AlRayaTheme.navyBright)
                            .scaleEffect(0.7)
                    case .failure:
                        fallbackPlaceholder
                    @unknown default:
                        fallbackPlaceholder
                    }
                }
            } else {
                fallbackPlaceholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var fallbackPlaceholder: some View {
        Image("AppLogo")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .opacity(0.92)
    }
}

struct QualityBadge: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundColor(AlRayaTheme.gold)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AlRayaTheme.goldSoft)
            .clipShape(Capsule())
    }
}

struct LiveBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(AlRayaTheme.liveRed)
                .frame(width: 6, height: 6)
            Text("مباشر")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(AlRayaTheme.liveRed.opacity(0.24))
        .overlay(
            Capsule().stroke(AlRayaTheme.liveRed.opacity(0.65), lineWidth: 0.8)
        )
        .clipShape(Capsule())
    }
}

struct SearchBarView: View {
    @Binding var text: String
    var placeholder: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(AlRayaTheme.textSecondary)
                .font(.system(size: 15, weight: .medium))

            TextField(placeholder, text: $text)
                .foregroundColor(AlRayaTheme.textPrimary)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(AlRayaTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(AlRayaTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct ChannelRowView: View {
    let channel: TVChannel
    let isFavorite: Bool
    let onTap: () -> Void
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    ChannelLogoView(urlString: channel.logoURL, fallbackText: channel.name, size: 52)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(channel.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AlRayaTheme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text("\(channel.countryFlag) \(channel.countryNameAr)")
                                .font(.system(size: 12))
                                .foregroundColor(AlRayaTheme.textSecondary)
                                .lineLimit(1)

                            Text("•")
                                .font(.system(size: 11))
                                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.6))

                            Text(channel.primaryCategoryAr)
                                .font(.system(size: 12))
                                .foregroundColor(AlRayaTheme.textSecondary)
                                .lineLimit(1)
                        }

                        HStack(spacing: 6) {
                            if let quality = channel.bestQuality {
                                QualityBadge(text: quality)
                            }
                            if channel.streams.count > 1 {
                                Text("\(channel.streams.count) مصادر")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(AlRayaTheme.textSecondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(AlRayaTheme.surfaceElevated)
                                    .clipShape(Capsule())
                            }
                            if channel.isAllGeoBlocked {
                                Text("مقيد جغرافياً")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onToggleFavorite) {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(isFavorite ? AlRayaTheme.liveRed : AlRayaTheme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(AlRayaTheme.surfaceElevated.opacity(0.85))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AlRayaTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            AppLogoBadge(size: 64, showGlow: true)

            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(AlRayaTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(.system(size: 14))
                .foregroundColor(AlRayaTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(AlRayaTheme.navyBright)
                        .clipShape(Capsule())
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 52)
    }
}
