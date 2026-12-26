import SwiftUI
import AVKit
import AVFoundation
import UIKit

enum PlaybackState: Equatable {
    case loading
    case playing
    case failed(String)
}

@MainActor
final class StreamPlayerManager: ObservableObject {
    let player: AVPlayer = AVPlayer()
    @Published var state: PlaybackState = .loading
    @Published var currentStreamIndex: Int = 0

    private var itemStatusObserver: NSKeyValueObservation?
    private var timeControlObserver: NSKeyValueObservation?
    private var failedToPlayObserver: NSObjectProtocol?

    init() {
        player.preventsDisplaySleepDuringVideoPlayback = true
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
        configureAudioSession()
    }

    deinit {
        itemStatusObserver?.invalidate()
        timeControlObserver?.invalidate()
        if let observer = failedToPlayObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [])
        try? session.setActive(true)
    }

    func play(channel: TVChannel, streamIndex: Int = 0) {
        stopObservers()
        guard !channel.streams.isEmpty else {
            state = .failed("لا يوجد رابط بث متاح لهذه القناة.")
            return
        }

        let safeIndex = min(max(0, streamIndex), channel.streams.count - 1)
        currentStreamIndex = safeIndex
        let source = channel.streams[safeIndex]

        guard let url = URL(string: source.url) else {
            state = .failed("رابط البث غير صالح.")
            return
        }

        state = .loading
        configureAudioSession()

        var headers: [String: String] = [:]
        if let ua = source.userAgent, !ua.isEmpty {
            headers["User-Agent"] = ua
        } else {
            headers["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15"
        }
        if let ref = source.referrer, !ref.isEmpty {
            headers["Referer"] = ref
        }

        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": headers]
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 4.0

        player.replaceCurrentItem(with: item)
        player.automaticallyWaitsToMinimizeStalling = true

        itemStatusObserver = item.observe(\.status, options: [.new, .initial]) { [weak self] observedItem, _ in
            let currentStatus = observedItem.status
            let errorText = observedItem.error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch currentStatus {
                case .readyToPlay:
                    self.state = .playing
                case .failed:
                    self.state = .failed(errorText ?? "تعذر تشغيل هذا البث حالياً.")
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }

        timeControlObserver = player.observe(\.timeControlStatus, options: [.new]) { [weak self] observedPlayer, _ in
            let controlStatus = observedPlayer.timeControlStatus
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch controlStatus {
                case .playing:
                    self.state = .playing
                case .waitingToPlayAtSpecifiedRate:
                    if case .failed = self.state {
                        return
                    }
                    self.state = .loading
                case .paused:
                    break
                @unknown default:
                    break
                }
            }
        }

        failedToPlayObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            let err = (notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?.localizedDescription
            Task { @MainActor [weak self] in
                self?.state = .failed(err ?? "انقطع البث فجأة.")
            }
        }

        player.play()
    }

    func stop() {
        stopObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func stopObservers() {
        itemStatusObserver?.invalidate()
        itemStatusObserver = nil
        timeControlObserver?.invalidate()
        timeControlObserver = nil
        if let observer = failedToPlayObserver {
            NotificationCenter.default.removeObserver(observer)
            failedToPlayObserver = nil
        }
    }
}

struct NativeVideoPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.delegate = context.coordinator
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.entersFullScreenWhenPlaybackBegins = false
        controller.exitsFullScreenWhenPlaybackEnds = false
        controller.updatesNowPlayingInfoCenter = false
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .black
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            willBeginFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
        ) {
            let player = playerViewController.player
            coordinator.animate(alongsideTransition: nil) { _ in
                if let player = player, player.timeControlStatus == .paused {
                    player.play()
                }
            }
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
        ) {
            let player = playerViewController.player
            coordinator.animate(alongsideTransition: nil) { _ in
                if let player = player, player.timeControlStatus == .paused {
                    player.play()
                }
            }
        }
    }
}

struct PlayerView: View {
    @EnvironmentObject private var store: ChannelStore
    @Environment(\.dismiss) private var dismiss

    @State private var activeChannel: TVChannel
    @StateObject private var playerManager = StreamPlayerManager()
    @State private var hasStartedPlayback: Bool = false

    init(channel: TVChannel) {
        _activeChannel = State(initialValue: channel)
    }

    private var currentSource: StreamSource? {
        guard activeChannel.streams.indices.contains(playerManager.currentStreamIndex) else {
            return activeChannel.streams.first
        }
        return activeChannel.streams[playerManager.currentStreamIndex]
    }

    private var relatedChannels: [TVChannel] {
        store.relatedChannels(for: activeChannel, limit: 30)
    }

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            if !AppIntegrityGuard.verifyIntegrity() {
                TamperBlockedView()
            } else {
                VStack(spacing: 0) {
                    topBar
                    videoContainer
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            channelInfoCard
                            if activeChannel.streams.count > 1 {
                                streamSelectorSection
                            }
                            refreshStreamButton
                            if !relatedChannels.isEmpty {
                                relatedSection
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard !hasStartedPlayback else { return }
            hasStartedPlayback = true
            if AppIntegrityGuard.verifyIntegrity() {
                playerManager.play(channel: activeChannel, streamIndex: 0)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                playerManager.stop()
                dismiss()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                    Text("إغلاق")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(AlRayaTheme.surfaceElevated)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 7) {
                AppLogoBadge(size: 26)
                Text(AppIntegrityGuard.appName)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white)
                LiveBadge()
            }

            Spacer()

            Button {
                store.toggleFavorite(activeChannel)
            } label: {
                Image(systemName: store.isFavorite(activeChannel) ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(store.isFavorite(activeChannel) ? AlRayaTheme.liveRed : .white)
                    .frame(width: 36, height: 36)
                    .background(AlRayaTheme.surfaceElevated)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(AlRayaTheme.background)
    }

    private var videoContainer: some View {
        ZStack {
            Color.black

            NativeVideoPlayer(player: playerManager.player)

            // Subtle non-intrusive Al-Raya brand watermark
            VStack {
                HStack {
                    Spacer()
                    HStack(spacing: 5) {
                        AppLogoBadge(size: 20)
                        Text(AppIntegrityGuard.appName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AlRayaTheme.background.opacity(0.55))
                    .clipShape(Capsule())
                    .padding(10)
                }
                Spacer()
            }
            .allowsHitTesting(false)

            switch playerManager.state {
            case .loading:
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(AlRayaTheme.gold)
                        .scaleEffect(1.2)
                    Text("جاري الاتصال بالبث المباشر...")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding(18)
                .background(Color.black.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            case .playing:
                EmptyView()

            case .failed(let message):
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(AlRayaTheme.gold)

                    Text("تعذر تشغيل البث")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)

                    Text("قد يكون البث متوقفاً مؤقتاً أو مقيداً جغرافياً.\n\(message)")
                        .font(.system(size: 12))
                        .foregroundColor(AlRayaTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(.horizontal, 12)

                    HStack(spacing: 10) {
                        Button {
                            playerManager.play(channel: activeChannel, streamIndex: playerManager.currentStreamIndex)
                        } label: {
                            Label("إعادة المحاولة", systemImage: "arrow.clockwise")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(AlRayaTheme.gold)
                                .clipShape(Capsule())
                        }

                        if activeChannel.streams.count > 1 {
                            let nextIndex = (playerManager.currentStreamIndex + 1) % activeChannel.streams.count
                            Button {
                                playerManager.play(channel: activeChannel, streamIndex: nextIndex)
                            } label: {
                                Label("بث بديل", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(AlRayaTheme.surfaceElevated)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.86))
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
    }

    private var channelInfoCard: some View {
        HStack(spacing: 14) {
            ChannelLogoView(urlString: activeChannel.logoURL, fallbackText: activeChannel.name, size: 58)

            VStack(alignment: .leading, spacing: 5) {
                Text(activeChannel.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text("\(activeChannel.countryFlag) \(activeChannel.countryNameAr)")
                        .font(.system(size: 13))
                        .foregroundColor(AlRayaTheme.textSecondary)

                    Text("•")
                        .foregroundColor(AlRayaTheme.textSecondary.opacity(0.6))

                    Text(activeChannel.primaryCategoryAr)
                        .font(.system(size: 13))
                        .foregroundColor(AlRayaTheme.textSecondary)
                }

                if let q = currentSource?.quality, !q.isEmpty {
                    QualityBadge(text: q)
                }
            }
            Spacer()
        }
        .padding(14)
        .background(AlRayaTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var streamSelectorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("مصادر البث المتاحة (\(activeChannel.streams.count))")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(activeChannel.streams.enumerated()), id: \.element.id) { idx, source in
                        let isSelected = idx == playerManager.currentStreamIndex
                        Button {
                            playerManager.play(channel: activeChannel, streamIndex: idx)
                        } label: {
                            Text(source.displayLabel(index: idx))
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                                .foregroundColor(isSelected ? .black : .white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(isSelected ? AlRayaTheme.gold : AlRayaTheme.surface)
                                .overlay(
                                    Capsule().stroke(isSelected ? AlRayaTheme.gold : AlRayaTheme.border, lineWidth: 1)
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var refreshStreamButton: some View {
        Button {
            playerManager.play(channel: activeChannel, streamIndex: playerManager.currentStreamIndex)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .bold))
                Text("تحديث البث")
                    .font(.system(size: 16, weight: .bold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                LinearGradient(
                    colors: [AlRayaTheme.navyBright, AlRayaTheme.surfaceElevated],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AlRayaTheme.gold.opacity(0.65), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: AlRayaTheme.navyBright.opacity(0.28), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var relatedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("قنوات مقترحة")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            LazyVStack(spacing: 10) {
                ForEach(relatedChannels) { channel in
                    ChannelRowView(
                        channel: channel,
                        isFavorite: store.isFavorite(channel),
                        onTap: {
                            activeChannel = channel
                            store.recordRecent(channel.id)
                            playerManager.play(channel: channel, streamIndex: 0)
                        },
                        onToggleFavorite: {
                            store.toggleFavorite(channel)
                        }
                    )
                }
            }
        }
    }
}
