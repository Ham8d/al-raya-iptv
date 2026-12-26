import SwiftUI

enum AlRayaTheme {
    // Deep Royal Navy Palette (كحلي ملكي هادئ — الفخامة الهادئة)
    static let background = Color(red: 0.020, green: 0.055, blue: 0.165)       // #050E2A
    static let surface = Color(red: 0.051, green: 0.118, blue: 0.290)          // #0D1E4A
    static let surfaceQuiet = Color(red: 0.063, green: 0.137, blue: 0.329).opacity(0.62)
    static let surfaceElevated = Color(red: 0.078, green: 0.169, blue: 0.400)  // #142B66
    static let navyBright = Color(red: 0.145, green: 0.388, blue: 0.922)       // #2563EB
    static let navySoft = Color(red: 0.231, green: 0.510, blue: 0.961).opacity(0.16)
    static let gold = Color(red: 0.961, green: 0.773, blue: 0.259)             // #F5C542
    static let goldSoft = Color(red: 0.961, green: 0.773, blue: 0.259).opacity(0.14)
    static let liveRed = Color(red: 0.937, green: 0.267, blue: 0.267)          // #EF4444
    static let textPrimary = Color.white
    static let textSecondary = Color(red: 0.557, green: 0.655, blue: 0.859)    // #8EA7DB
    static let border = Color(red: 0.667, green: 0.784, blue: 1.0).opacity(0.12)
    static let divider = Color(red: 0.667, green: 0.784, blue: 1.0).opacity(0.09)

    static let backgroundGradient = LinearGradient(
        colors: [
            Color(red: 0.024, green: 0.075, blue: 0.204),
            Color(red: 0.012, green: 0.039, blue: 0.118)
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
                        lineWidth: size >= 80 ? 2.5 : 1.3
                    )
            )
            .shadow(
                color: showGlow ? AlRayaTheme.navyBright.opacity(0.38) : Color.black.opacity(0.30),
                radius: showGlow ? 12 : 4,
                x: 0,
                y: showGlow ? 5 : 2
            )
    }
}

struct ChannelLogoView: View {
    let urlString: String?
    let fallbackText: String
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(red: 0.016, green: 0.043, blue: 0.118).opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .padding(5)
                    case .empty:
                        ProgressView()
                            .tint(AlRayaTheme.textSecondary)
                            .scaleEffect(0.65)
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
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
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
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundColor(AlRayaTheme.gold)
            .padding(.horizontal, 7)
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
        .background(AlRayaTheme.liveRed.opacity(0.22))
        .overlay(
            Capsule().stroke(AlRayaTheme.liveRed.opacity(0.55), lineWidth: 0.8)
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
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

/// Style A — Quiet Luxury (Apple TV+ / iOS 18 Pro) Channel Card
struct ChannelRowView: View {
    let channel: TVChannel
    let isFavorite: Bool
    let onTap: () -> Void
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 13) {
                    ChannelLogoView(urlString: channel.logoURL, fallbackText: channel.name, size: 46)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(channel.name)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AlRayaTheme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 5) {
                            Text(channel.countryNameAr)
                                .font(.system(size: 12))
                                .foregroundColor(AlRayaTheme.textSecondary)
                                .lineLimit(1)

                            Text("•")
                                .font(.system(size: 11))
                                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.45))

                            Text(channel.primaryCategoryAr)
                                .font(.system(size: 12))
                                .foregroundColor(AlRayaTheme.textSecondary)
                                .lineLimit(1)

                            if let quality = channel.bestQuality, !quality.isEmpty {
                                Text("•")
                                    .font(.system(size: 11))
                                    .foregroundColor(AlRayaTheme.textSecondary.opacity(0.45))

                                Text(quality.uppercased())
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(channel.isBeINChannel ? AlRayaTheme.gold : Color(red: 0.576, green: 0.773, blue: 0.992))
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
                    .font(.system(size: 17, weight: .regular))
                    .foregroundColor(isFavorite ? AlRayaTheme.liveRed : AlRayaTheme.textSecondary.opacity(0.55))
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Image(systemName: "chevron.left")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.42))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                        .padding(.horizontal, 24)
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
