import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var selectedTab: Int = 0

    var body: some View {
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
        .task {
            await store.loadInitialDataIfNeeded()
        }
    }
}
