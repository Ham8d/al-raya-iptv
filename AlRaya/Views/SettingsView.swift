import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: ChannelStore
    @Environment(\.dismiss) private var dismiss

    @State private var playlistName: String = ""
    @State private var playlistURL: String = ""
    @State private var isAddingPlaylist: Bool = false
    @State private var alertMessage: String? = nil

    private let quickPresets: [(name: String, url: String)] = [
        ("قنوات العراق (M3U)", "https://iptv-org.github.io/iptv/countries/iq.m3u"),
        ("القنوات العربية (M3U)", "https://iptv-org.github.io/iptv/languages/ara.m3u"),
        ("الرياضة العالمية (M3U)", "https://iptv-org.github.io/iptv/categories/sports.m3u"),
        ("الأخبار العالمية (M3U)", "https://iptv-org.github.io/iptv/categories/news.m3u")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم القائمة (مثال: قنواتي)", text: $playlistName)
                    TextField("رابط M3U أو M3U8", text: $playlistURL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)

                    Button {
                        addPlaylist()
                    } label: {
                        HStack {
                            if isAddingPlaylist {
                                ProgressView()
                                    .tint(AlRayaTheme.gold)
                            } else {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(AlRayaTheme.gold)
                            }
                            Text(isAddingPlaylist ? "جاري تحميل القائمة..." : "إضافة قائمة M3U")
                                .fontWeight(.semibold)
                                .foregroundColor(AlRayaTheme.gold)
                        }
                    }
                    .disabled(isAddingPlaylist || playlistURL.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("إضافة قائمة بث مخصصة (M3U)")
                } footer: {
                    Text("يدعم التطبيق جميع روابط M3U و M3U8 من iptv-org.github.io أو أي مصدر بث مباشر.")
                }

                Section("روابط سريعة من iptv-org") {
                    ForEach(quickPresets, id: \.url) { preset in
                        Button {
                            playlistName = preset.name
                            playlistURL = preset.url
                            addPlaylist()
                        } label: {
                            HStack {
                                Image(systemName: "bolt.fill")
                                    .foregroundColor(AlRayaTheme.gold)
                                Text(preset.name)
                                    .foregroundColor(.white)
                                Spacer()
                                Image(systemName: "plus")
                                    .font(.caption)
                                    .foregroundColor(AlRayaTheme.textSecondary)
                            }
                        }
                        .disabled(isAddingPlaylist)
                    }
                }

                if !store.customPlaylists.isEmpty {
                    Section("القوائم المضافة (\(store.customPlaylists.count))") {
                        ForEach(store.customPlaylists) { playlist in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(playlist.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text("\(playlist.channelCount) قناة • \(playlist.url)")
                                        .font(.system(size: 11))
                                        .foregroundColor(AlRayaTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.removeCustomPlaylist(playlist)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundColor(AlRayaTheme.liveRed)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Section("تصفية البث والبيانات") {
                    Toggle("إخفاء القنوات المقيدة جغرافياً", isOn: $store.hideGeoBlocked)
                        .tint(AlRayaTheme.gold)

                    HStack {
                        Text("إجمالي القنوات")
                        Spacer()
                        Text("\(store.allAvailableChannels.count)")
                            .foregroundColor(AlRayaTheme.gold)
                    }

                    HStack {
                        Text("عدد الدول")
                        Spacer()
                        Text("\(store.countries.count)")
                            .foregroundColor(AlRayaTheme.textSecondary)
                    }

                    if let updated = store.lastUpdated {
                        HStack {
                            Text("آخر تحديث")
                            Spacer()
                            Text(updated.formatted(date: .abbreviated, time: .shortened))
                                .foregroundColor(AlRayaTheme.textSecondary)
                        }
                    }

                    Button {
                        Task { await store.clearCacheAndReload() }
                    } label: {
                        Label("تحديث قاعدة القنوات من iptv-org الآن", systemImage: "arrow.clockwise")
                            .foregroundColor(AlRayaTheme.gold)
                    }
                }

                Section("عن التطبيق") {
                    HStack {
                        Text("التطبيق")
                        Spacer()
                        Text("الراية (Al-Raya) v1.0.0")
                            .foregroundColor(AlRayaTheme.textSecondary)
                    }
                    HStack {
                        Text("مصدر البثوث")
                        Spacer()
                        Text("iptv-org.github.io")
                            .foregroundColor(AlRayaTheme.gold)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AlRayaTheme.background)
            .navigationTitle("الإعدادات وقوائم M3U")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("تم") {
                        dismiss()
                    }
                    .foregroundColor(AlRayaTheme.gold)
                    .fontWeight(.bold)
                }
            }
            .alert("تنبيه", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("حسناً", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func addPlaylist() {
        let name = playlistName
        let url = playlistURL
        isAddingPlaylist = true
        Task {
            do {
                try await store.addCustomPlaylist(name: name, urlString: url)
                playlistName = ""
                playlistURL = ""
                alertMessage = "تمت إضافة القائمة بنجاح! يمكنك مشاهدتها من الرئيسية أو تبويب «مكتبتي -> قوائمي»."
            } catch {
                alertMessage = error.localizedDescription
            }
            isAddingPlaylist = false
        }
    }
}
