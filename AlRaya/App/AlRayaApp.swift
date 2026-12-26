import SwiftUI
import AVFoundation
import UIKit

@main
struct AlRayaApp: App {
    @StateObject private var store = ChannelStore()
    private let integrityOK = AppIntegrityGuard.verifyIntegrity()

    init() {
        configureAppearance()
        configureAudioSession()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if integrityOK {
                    ContentView()
                        .environmentObject(store)
                } else {
                    TamperBlockedView()
                }
            }
            .preferredColorScheme(.dark)
            .environment(\.layoutDirection, .rightToLeft)
        }
    }

    private func configureAppearance() {
        let navyTabBg = UIColor(red: 0.028, green: 0.072, blue: 0.205, alpha: 1.0)
        let navyNavBg = UIColor(red: 0.020, green: 0.055, blue: 0.165, alpha: 1.0)

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = navyTabBg
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = navyNavBg
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [])
    }
}
