import SwiftUI
import UserNotifications

enum MatchDayFilter: String, CaseIterable, Identifiable {
    case today = "اليوم"
    case tomorrow = "غداً"
    case upcoming = "القادمة"

    var id: String { rawValue }
}

@MainActor
final class MatchScheduleViewModel: ObservableObject {
    @Published var matches: [ScheduledMatch] = []
    @Published var isLoading: Bool = false
    @Published var reminderIDs: Set<String> = []
    @Published var toastMessage: String? = nil

    private let remindersKey = "alraya.matchReminderIDs"

    init() {
        if let saved = UserDefaults.standard.array(forKey: remindersKey) as? [String] {
            reminderIDs = Set(saved)
        }
        if let cached = MatchScheduleService.shared.loadCache() {
            matches = cached.matches
        }
    }

    func loadIfNeeded() async {
        if let cached = MatchScheduleService.shared.loadCache(),
           Date().timeIntervalSince(cached.updatedAt) < 2 * 3600,
           !cached.matches.isEmpty {
            matches = cached.matches
            return
        }
        await refresh()
    }

    func refresh() async {
        if isLoading { return }
        isLoading = true
        let fetched = await MatchScheduleService.shared.fetchAllUpcomingMatches()
        if !fetched.isEmpty {
            matches = fetched
            MatchScheduleService.shared.saveCache(
                CachedMatchSchedule(matches: fetched, updatedAt: Date())
            )
        }
        isLoading = false
    }

    func toggleReminder(for match: ScheduledMatch) {
        if reminderIDs.contains(match.id) {
            reminderIDs.remove(match.id)
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [match.id])
            persistReminders()
            showToast("تم إلغاء التذكير لمباراة \(match.homeTeam) × \(match.awayTeam)")
            return
        }

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                guard granted else {
                    self.showToast("يرجى السماح بالإشعارات من إعدادات الآيفون لتفعيل التذكير.")
                    return
                }
                let content = UNMutableNotificationContent()
                content.title = "⚽️ قريباً: \(match.homeTeam) × \(match.awayTeam)"
                content.body = "\(match.leagueNameAr) • الساعة \(match.formattedLocalTime) — شاهدها الآن على تطبيق الراية"
                content.sound = .default

                let fireDate = match.kickoffDate.addingTimeInterval(-15 * 60)
                let interval = max(5, fireDate.timeIntervalSinceNow)
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let request = UNNotificationRequest(identifier: match.id, content: content, trigger: trigger)

                UNUserNotificationCenter.current().add(request)
                self.reminderIDs.insert(match.id)
                self.persistReminders()
                self.showToast("تم تفعيل التذكير قبل مباراة \(match.homeTeam) × \(match.awayTeam) بـ 15 دقيقة")
            }
        }
    }

    private func persistReminders() {
        UserDefaults.standard.set(Array(reminderIDs), forKey: remindersKey)
    }

    private func showToast(_ text: String) {
        withAnimation { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            if self?.toastMessage == text {
                withAnimation { self?.toastMessage = nil }
            }
        }
    }
}

struct MatchesView: View {
    @EnvironmentObject private var store: ChannelStore
    @StateObject private var vm = MatchScheduleViewModel()

    @State private var selectedDay: MatchDayFilter = .today
    @State private var selectedLeagueID: String = "ALL"
    @State private var openTOD: Bool = false

    private var dayMatches: [ScheduledMatch] {
        let cal = Calendar.current
        switch selectedDay {
        case .today:
            return vm.matches.filter { cal.isDateInToday($0.kickoffDate) }
        case .tomorrow:
            return vm.matches.filter { cal.isDateInTomorrow($0.kickoffDate) }
        case .upcoming:
            return vm.matches.filter { !cal.isDateInToday($0.kickoffDate) && !cal.isDateInTomorrow($0.kickoffDate) }
        }
    }

    private var filteredMatches: [ScheduledMatch] {
        switch selectedLeagueID {
        case "ALL":
            return dayMatches
        case "BIG":
            return dayMatches.filter { $0.isBigMatch }
        default:
            return dayMatches.filter { $0.leagueID == selectedLeagueID }
        }
    }

    private var groupedByLeague: [(title: String, priority: Int, items: [ScheduledMatch])] {
        var dict: [String: (title: String, priority: Int, items: [ScheduledMatch])] = [:]
        for match in filteredMatches {
            let key = match.leagueID
            if var entry = dict[key] {
                entry.items.append(match)
                dict[key] = entry
            } else {
                dict[key] = ("\(match.leagueFlag) \(match.leagueNameAr)", match.leaguePriority, [match])
            }
        }
        return dict.values.sorted { $0.priority < $1.priority }
    }

    private var topHighlightMatch: ScheduledMatch? {
        guard selectedLeagueID == "ALL" else { return nil }
        return filteredMatches.first(where: { $0.isBigMatch })
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AlRayaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        daySegmentControl
                        leagueFilterStrip

                        if vm.isLoading && vm.matches.isEmpty {
                            VStack(spacing: 14) {
                                ProgressView()
                                    .tint(AlRayaTheme.gold)
                                    .scaleEffect(1.2)
                                Text("جاري تحميل جدول المباريات...")
                                    .font(.system(size: 14))
                                    .foregroundColor(AlRayaTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                        } else if filteredMatches.isEmpty {
                            EmptyStateView(
                                icon: "sportscourt",
                                title: "لا توجد مباريات في هذا اليوم",
                                subtitle: selectedDay == .today
                                    ? "جرّب الانتقال إلى «غداً» أو «القادمة» لمشاهدة أبرز المباريات."
                                    : "جرّب تغيير الفلتر أو اسحب للأسفل للتحديث.",
                                actionTitle: selectedDay != .upcoming ? "عرض المباريات القادمة" : "تحديث الجدول"
                            ) {
                                if selectedDay != .upcoming {
                                    selectedDay = .upcoming
                                    selectedLeagueID = "ALL"
                                } else {
                                    Task { await vm.refresh() }
                                }
                            }
                        } else {
                            if let hero = topHighlightMatch {
                                bigMatchHighlightCard(hero)
                            }

                            ForEach(groupedByLeague, id: \.title) { group in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(group.title)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text("\(group.items.count) مباراة")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundColor(AlRayaTheme.textSecondary)
                                    }
                                    .padding(.horizontal, 4)

                                    ForEach(group.items) { match in
                                        matchRowCard(match)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .refreshable {
                    await vm.refresh()
                }

                if let toast = vm.toastMessage {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(.black)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AlRayaTheme.gold)
                            .clipShape(Capsule())
                            .padding(.horizontal, 20)
                            .padding(.bottom, 18)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("أوقات المباريات")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AppLogoBadge(size: 30)
                }
            }
            .navigationDestination(isPresented: $openTOD) {
                TODView()
            }
            .task {
                await vm.loadIfNeeded()
            }
        }
    }

    private var daySegmentControl: some View {
        HStack(spacing: 6) {
            ForEach(MatchDayFilter.allCases) { day in
                let isSelected = selectedDay == day
                Button {
                    selectedDay = day
                } label: {
                    Text(day.rawValue)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isSelected ? .white : AlRayaTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(isSelected ? AlRayaTheme.navyBright : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var leagueFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                leagueChip(id: "ALL", title: "الكل")
                leagueChip(id: "BIG", title: "🔥 القمم المهمة")
                ForEach(MatchScheduleService.supportedLeagues) { league in
                    leagueChip(id: league.id, title: "\(league.flag) \(league.shortNameAr)")
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func leagueChip(id: String, title: String) -> some View {
        let isSelected = selectedLeagueID == id
        return Button {
            selectedLeagueID = id
        } label: {
            Text(title)
                .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                .foregroundColor(isSelected ? .black : .white.opacity(0.92))
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(isSelected ? AlRayaTheme.gold : AlRayaTheme.surfaceQuiet)
                .overlay(
                    Capsule().stroke(isSelected ? AlRayaTheme.gold : AlRayaTheme.border, lineWidth: 1)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func bigMatchHighlightCard(_ match: ScheduledMatch) -> some View {
        let isReminded = vm.reminderIDs.contains(match.id)
        return VStack(spacing: 12) {
            Button {
                openTOD = true
            } label: {
                VStack(spacing: 14) {
                    HStack {
                        Text("🔥 أبرز قمة • \(match.leagueFlag) \(match.leagueNameAr)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AlRayaTheme.gold)
                            .lineLimit(1)
                        Spacer()
                        Text(match.formattedLocalDate)
                            .font(.system(size: 11.5))
                            .foregroundColor(AlRayaTheme.textSecondary)
                    }

                    HStack(spacing: 8) {
                        VStack(spacing: 7) {
                            ClubCrestView(urlString: match.homeLogoURL, teamName: match.homeTeam, size: 46)
                            Text(match.homeTeam)
                                .font(.system(size: 13.5, weight: .heavy))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(spacing: 4) {
                            Text(match.formattedLocalTime)
                                .font(.system(size: 12.5, weight: .heavy))
                                .foregroundColor(.black)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(AlRayaTheme.gold)
                                .clipShape(Capsule())
                            Text(match.roundLabel)
                                .font(.system(size: 10.5))
                                .foregroundColor(AlRayaTheme.textSecondary)
                        }

                        VStack(spacing: 7) {
                            ClubCrestView(urlString: match.awayLogoURL, teamName: match.awayTeam, size: 46)
                            Text(match.awayTeam)
                                .font(.system(size: 13.5, weight: .heavy))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(AlRayaTheme.divider)
                .frame(height: 1)

            HStack {
                Button {
                    openTOD = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.tv.fill")
                            .font(.system(size: 12))
                        Text("مشاهدة عبر قنوات TOD")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(Color(red: 0.576, green: 0.773, blue: 0.992))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    vm.toggleReminder(for: match)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isReminded ? "bell.fill" : "bell")
                            .font(.system(size: 11.5))
                        Text(isReminded ? "تم التذكير" : "ذكّرني")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(isReminded ? Color(red: 0.525, green: 0.937, blue: 0.675) : .white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(isReminded ? Color.green.opacity(0.20) : Color.white.opacity(0.08))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(15)
        .background(
            LinearGradient(
                colors: [AlRayaTheme.surfaceElevated.opacity(0.9), AlRayaTheme.surface.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AlRayaTheme.gold.opacity(0.38), lineWidth: 1.1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func matchRowCard(_ match: ScheduledMatch) -> some View {
        let isReminded = vm.reminderIDs.contains(match.id)
        return VStack(spacing: 10) {
            Button {
                openTOD = true
            } label: {
                HStack(spacing: 8) {
                    VStack(spacing: 6) {
                        ClubCrestView(urlString: match.homeLogoURL, teamName: match.homeTeam, size: 36)
                        Text(match.homeTeam)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 3) {
                        Text(match.formattedLocalTime)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color(red: 0.576, green: 0.773, blue: 0.992))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(AlRayaTheme.navyBright.opacity(0.24))
                            .overlay(
                                Capsule().stroke(Color(red: 0.576, green: 0.773, blue: 0.992).opacity(0.24), lineWidth: 1)
                            )
                            .clipShape(Capsule())

                        Text(match.formattedLocalDate)
                            .font(.system(size: 10.5))
                            .foregroundColor(AlRayaTheme.textSecondary)
                    }

                    VStack(spacing: 6) {
                        ClubCrestView(urlString: match.awayLogoURL, teamName: match.awayTeam, size: 36)
                        Text(match.awayTeam)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(AlRayaTheme.divider)
                .frame(height: 1)

            HStack {
                Button {
                    openTOD = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "tv.fill")
                            .font(.system(size: 11))
                        Text("قنوات TOD")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("• \(match.roundLabel)")
                            .font(.system(size: 11))
                            .foregroundColor(AlRayaTheme.textSecondary.opacity(0.8))
                    }
                    .foregroundColor(AlRayaTheme.textSecondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    vm.toggleReminder(for: match)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isReminded ? "bell.fill" : "bell")
                            .font(.system(size: 11))
                        Text(isReminded ? "مفعّل" : "ذكّرني")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(isReminded ? Color(red: 0.525, green: 0.937, blue: 0.675) : AlRayaTheme.gold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(isReminded ? Color.green.opacity(0.18) : Color.white.opacity(0.06))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AlRayaTheme.surfaceQuiet)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AlRayaTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Clean club crest image with graceful shield fallback when a team badge is unavailable.
struct ClubCrestView: View {
    let urlString: String?
    let teamName: String
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.016, green: 0.043, blue: 0.118).opacity(0.82))
                .overlay(
                    Circle().stroke(Color.white.opacity(0.10), lineWidth: 1)
                )

            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .padding(size * 0.14)
                    case .empty:
                        ProgressView()
                            .tint(AlRayaTheme.textSecondary)
                            .scaleEffect(0.55)
                    case .failure:
                        fallbackCrest
                    @unknown default:
                        fallbackCrest
                    }
                }
            } else {
                fallbackCrest
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var fallbackCrest: some View {
        ZStack {
            Image(systemName: "shield.fill")
                .font(.system(size: size * 0.52))
                .foregroundColor(AlRayaTheme.navyBright.opacity(0.55))
            Text(String(teamName.prefix(2)))
                .font(.system(size: max(9, size * 0.25), weight: .bold))
                .foregroundColor(.white)
        }
    }
}
