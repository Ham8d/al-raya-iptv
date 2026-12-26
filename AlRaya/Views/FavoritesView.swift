import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var selectedSegment: Int = 0
    @State private var showSettings: Bool = false

    private var activeList: [TVChannel] {
        switch selectedSegment {
        case 0: return store.favoriteChannels
        case 1: return store.recentChannels
        default: return store.allCustomChannels
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.background.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        Picker("المكتبة", selection: $selectedSegment) {
                            Text("المفضلة (\(store.favoriteChannels.count))").tag(0)
                            Text("الأخيرة (\(store.recentChannels.count))").tag(1)
                            Text("قوائمي (\(store.allCustomChannels.count))").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, 6)

                        if activeList.isEmpty {
                            emptyPlaceholder
                        } else {
                            ForEach(activeList) { channel in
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
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("مكتبتي")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(AlRayaTheme.gold)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(store)
            }
        }
    }

    @ViewBuilder
    private var emptyPlaceholder: some View {
        if selectedSegment == 0 {
            EmptyStateView(
                icon: "heart.slash",
                title: "المفضلة فارغة",
                subtitle: "اضغط على أيقونة القلب بجانب أي قناة لإضافتها هنا والوصول إليها بسرعة."
            )
        } else if selectedSegment == 1 {
            EmptyStateView(
                icon: "clock",
                title: "لا يوجد سجل مشاهدة",
                subtitle: "ستظهر هنا آخر القنوات التي قمت بتشغيلها تلقائياً."
            )
        } else {
            EmptyStateView(
                icon: "list.bullet.rectangle.portrait",
                title: "لم تضف قوائم M3U بعد",
                subtitle: "يمكنك إضافة أي رابط بث M3U / M3U8 مخصص من iptv-org أو غيره.",
                actionTitle: "إضافة رابط M3U"
            ) {
                showSettings = true
            }
        }
    }
}
