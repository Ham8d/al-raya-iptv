import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ChannelStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: Int = 0

    var body: some View {
        Group {
            if store.remoteConfig.maintenanceMode {
                MaintenanceOverlayView(message: store.remoteConfig.maintenanceMessage) {
                    Task { await store.refreshAdminFeed() }
                }
            } else if store.needsForceUpdate {
                ForceUpdateOverlayView(
                    message: store.remoteConfig.updateMessage,
                    updateURLString: store.remoteConfig.updateUrl
                ) {
                    Task { await store.refreshAdminFeed() }
                }
            } else {
                TabView(selection: $selectedTab) {
                    HomeView(onOpenSettings: { selectedTab = 4 })
                        .tabItem {
                            Label("الرئيسية", systemImage: "play.tv.fill")
                        }
                        .tag(0)

                    CountriesView()
                        .tabItem {
                            Label("الدول", systemImage: "globe.europe.africa.fill")
                        }
                        .tag(1)

                    CategoriesView()
                        .tabItem {
                            Label("التصنيفات", systemImage: "square.grid.2x2.fill")
                        }
                        .tag(2)

                    FavoritesView()
                        .tabItem {
                            Label("المفضلة", systemImage: "heart.fill")
                        }
                        .tag(3)

                    SettingsView()
                        .tabItem {
                            Label("الإعدادات", systemImage: "gearshape.fill")
                        }
                        .tag(4)
                }
                .tint(AlRayaTheme.gold)
                .fullScreenCover(item: $store.selectedChannel) { channel in
                    PlayerView(channel: channel)
                        .environmentObject(store)
                }
            }
        }
        .task {
            await store.loadInitialDataIfNeeded()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task { await store.refreshAdminFeed() }
            }
        }
    }
}
