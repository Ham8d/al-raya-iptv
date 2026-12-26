import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var store: ChannelStore

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        if store.favoriteChannels.isEmpty {
                            EmptyStateView(
                                icon: "heart.slash",
                                title: "المفضلة فارغة",
                                subtitle: "اضغط على أيقونة القلب بجانب أي قناة لإضافتها هنا والوصول إليها بسرعة."
                            )
                        } else {
                            ForEach(store.favoriteChannels) { channel in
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
                    .padding(.top, 10)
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
}
