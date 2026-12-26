import SwiftUI

struct ChannelListView: View {
    @EnvironmentObject private var store: ChannelStore

    let title: String
    let subtitle: String?
    let sourceChannels: [TVChannel]

    @State private var searchText: String = ""
    @State private var selectedCategory: String? = nil
    @State private var displayLimit: Int = 80

    private var availableCategories: [String] {
        var counts: [String: Int] = [:]
        for ch in sourceChannels {
            for cat in ch.categories {
                counts[cat.lowercased(), default: 0] += 1
            }
        }
        return counts.sorted { $0.value > $1.value }.map { $0.key }
    }

    private var filteredChannels: [TVChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return sourceChannels.filter { ch in
            if let cat = selectedCategory {
                if !ch.categories.contains(where: { $0.lowercased() == cat }) {
                    return false
                }
            }
            if query.isEmpty { return true }
            return ch.matches(query: query)
        }
    }

    private var displayedChannels: [TVChannel] {
        Array(filteredChannels.prefix(displayLimit))
    }

    var body: some View {
        ZStack {
            AlRayaTheme.backgroundGradient.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 12) {
                    SearchBarView(text: $searchText, placeholder: "ابحث داخل \(title)...")
                        .padding(.top, 8)

                    if availableCategories.count > 1 {
                        categoryFilterBar
                    }

                    HStack {
                        Text("\(filteredChannels.count) قناة")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AlRayaTheme.textSecondary)
                        Spacer()
                        if let subtitle = subtitle {
                            Text(subtitle)
                                .font(.system(size: 12))
                                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.8))
                        }
                    }
                    .padding(.horizontal, 4)

                    if displayedChannels.isEmpty {
                        EmptyStateView(
                            icon: "magnifyingglass",
                            title: "لا توجد نتائج",
                            subtitle: "جرّب البحث بكلمة أخرى أو تغيير التصنيف."
                        )
                    } else {
                        ForEach(displayedChannels) { channel in
                            ChannelRowView(
                                channel: channel,
                                isFavorite: store.isFavorite(channel),
                                onTap: { store.play(channel) },
                                onToggleFavorite: { store.toggleFavorite(channel) }
                            )
                            .onAppear {
                                if channel.id == displayedChannels.last?.id && displayedChannels.count < filteredChannels.count {
                                    displayLimit += 80
                                }
                            }
                        }

                        if displayedChannels.count < filteredChannels.count {
                            Button {
                                displayLimit += 100
                            } label: {
                                Text("عرض المزيد (\(filteredChannels.count - displayedChannels.count) متبقية)")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AlRayaTheme.gold)
                                    .padding(.vertical, 12)
                                    .frame(maxWidth: .infinity)
                                    .background(AlRayaTheme.surface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(AlRayaTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                AppLogoBadge(size: 28)
            }
        }
        .onChange(of: searchText) { _ in
            displayLimit = 80
        }
        .onChange(of: selectedCategory) { _ in
            displayLimit = 80
        }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "الكل", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(availableCategories.prefix(18), id: \.self) { catID in
                    filterChip(
                        title: IPTVLocalization.categoryNameAr(for: catID),
                        isSelected: selectedCategory == catID
                    ) {
                        selectedCategory = (selectedCategory == catID) ? nil : catID
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                .foregroundColor(isSelected ? .black : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(isSelected ? AlRayaTheme.gold : AlRayaTheme.surface)
                .overlay(
                    Capsule().stroke(isSelected ? AlRayaTheme.gold : AlRayaTheme.border, lineWidth: 1)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
