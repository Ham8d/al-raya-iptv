import SwiftUI

struct CategoriesView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var searchText: String = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var filteredCategories: [CategoryGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty { return store.categories }
        return store.categories.filter {
            $0.nameAr.lowercased().contains(query) || $0.nameEn.lowercased().contains(query)
        }
    }

    private var showsTODCard: Bool {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return q.isEmpty || "tod".contains(q) || "bein".contains(q) || q.contains("tod") || q.contains("bein")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        SearchBarView(text: $searchText, placeholder: "ابحث في التصنيفات...")
                            .padding(.top, 6)

                        if showsTODCard && store.remoteConfig.todSectionEnabled {
                            NavigationLink {
                                TODView()
                            } label: {
                                TODSectionBannerCard(
                                    channelCount: store.todChannels.count,
                                    title: store.remoteConfig.todTitle
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        if filteredCategories.isEmpty && !(showsTODCard && store.remoteConfig.todSectionEnabled) {
                            EmptyStateView(
                                icon: "square.grid.2x2",
                                title: "لا توجد تصنيفات",
                                subtitle: "جرّب البحث باسم تصنيف آخر."
                            )
                        } else {
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Array(filteredCategories.enumerated()), id: \.element.id) { index, category in
                                    NavigationLink {
                                        ChannelListView(
                                            title: category.nameAr,
                                            subtitle: category.nameEn,
                                            sourceChannels: store.channels(forCategoryID: category.id)
                                        )
                                    } label: {
                                        categoryCard(category, accent: accentColor(for: index))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("التصنيفات")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AppLogoBadge(size: 30)
                }
            }
        }
    }

    private func categoryCard(_ category: CategoryGroup, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.18))
                        .frame(width: 42, height: 42)
                    Image(systemName: category.sfSymbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(accent)
                }
                Spacer()
                Text("\(category.channelCount)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.14))
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(category.nameAr)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(category.nameEn)
                    .font(.system(size: 11))
                    .foregroundColor(AlRayaTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AlRayaTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func accentColor(for index: Int) -> Color {
        let palette: [Color] = [
            AlRayaTheme.navyBright,
            AlRayaTheme.gold,
            Color(red: 0.20, green: 0.80, blue: 0.56),
            Color(red: 0.95, green: 0.42, blue: 0.42),
            Color(red: 0.58, green: 0.52, blue: 0.98),
            Color(red: 0.22, green: 0.78, blue: 0.94)
        ]
        return palette[index % palette.count]
    }
}
