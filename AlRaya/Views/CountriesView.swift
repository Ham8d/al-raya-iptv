import SwiftUI

struct CountriesView: View {
    @EnvironmentObject private var store: ChannelStore
    @State private var searchText: String = ""
    @State private var arabOnly: Bool = false

    private var filteredCountries: [CountryGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.countries.filter { country in
            if arabOnly && !country.isArab { return false }
            if query.isEmpty { return true }
            return country.nameAr.lowercased().contains(query)
                || country.nameEn.lowercased().contains(query)
                || country.code.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        SearchBarView(text: $searchText, placeholder: "ابحث عن دولة (العراق، مصر، أمريكا...)")
                            .padding(.top, 6)

                        Picker("تصفية الدول", selection: $arabOnly) {
                            Text("كل دول العالم (\(store.countries.count))").tag(false)
                            Text("الدول العربية").tag(true)
                        }
                        .pickerStyle(.segmented)

                        if filteredCountries.isEmpty {
                            EmptyStateView(
                                icon: "globe",
                                title: "لم يتم العثور على دول",
                                subtitle: "جرّب البحث باسم دولة آخر."
                            )
                        } else {
                            ForEach(filteredCountries) { country in
                                NavigationLink {
                                    ChannelListView(
                                        title: "\(country.flag) \(country.nameAr)",
                                        subtitle: country.nameEn,
                                        sourceChannels: store.channels(forCountryCode: country.code)
                                    )
                                } label: {
                                    countryRow(country)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("الدول")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AppLogoBadge(size: 30)
                }
            }
        }
    }

    private func countryRow(_ country: CountryGroup) -> some View {
        HStack(spacing: 14) {
            Text(country.flag)
                .font(.system(size: 32))
                .frame(width: 46, height: 46)
                .background(AlRayaTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(country.nameAr)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text(country.nameEn)
                    .font(.system(size: 12))
                    .foregroundColor(AlRayaTheme.textSecondary)
            }

            Spacer()

            Text("\(country.channelCount)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(AlRayaTheme.gold)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(AlRayaTheme.goldSoft)
                .clipShape(Capsule())

            Image(systemName: "chevron.left")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AlRayaTheme.textSecondary.opacity(0.75))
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
