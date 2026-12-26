import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var selectedSegment: Int = 0

    private var activeList: [TVChannel] {
        selectedSegment == 0 ? store.favoriteChannels : store.recentChannels
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        Picker("المفضلة", selection: $selectedSegment) {
                            Text("المفضلة (\(store.favoriteChannels.count))").tag(0)
                            Text("الأخيرة (\(store.recentChannels.count))").tag(1)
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
            .navigationTitle("المفضلة")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AppLogoBadge(size: 30)
                }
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
        } else {
            EmptyStateView(
                icon: "clock",
                title: "لا يوجد سجل مشاهدة",
                subtitle: "ستظهر هنا آخر القنوات التي قمت بتشغيلها تلقائياً."
            )
        }
    }
}
