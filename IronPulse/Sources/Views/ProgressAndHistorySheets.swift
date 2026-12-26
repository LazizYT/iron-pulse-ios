import SwiftUI

struct ProgressAwardsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore

    private let goals = [7, 14, 21, 30]
    private var lang: AppLanguage { store.lang }

    private var monthDays: [(dayNumber: Int, epochDay: Int, visited: Bool, workedOut: Bool)] {
        let cal = Calendar.current
        let now = Date()
        guard let range = cal.range(of: .day, in: .month, for: now),
              let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: now)) else {
            return []
        }
        let visitedSet = Set(store.snapshot.visitedEpochDays)
        let sessionSet = Set(store.snapshot.sessions.map(\.epochDay))
        return range.compactMap { day -> (Int, Int, Bool, Bool)? in
            guard let date = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) else { return nil }
            let ep = IronFormatters.currentEpochDay(for: date)
            return (day, ep, visitedSet.contains(ep), sessionSet.contains(ep))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Streak Goal Selector
                    IronCard {
                        Text("ЦЕЛЬ СЕРИИ (ДНЕЙ ПОДРЯД)")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(IronColors.textSecondary)

                        HStack(spacing: 8) {
                            ForEach(goals, id: \.self) { g in
                                IronFilterChip(
                                    title: "\(g) дн.",
                                    isSelected: store.snapshot.streakGoalDays == g
                                ) {
                                    store.setStreakGoalDays(g)
                                }
                            }
                        }
                        .padding(.top, 12)

                        Text("Текущая серия: \(store.attendanceStreakDays) дн.")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(IronColors.lime)
                            .padding(.top, 12)
                    }

                    // Monthly Attendance Calendar
                    IronCard {
                        Text("КАЛЕНДАРЬ ПОСЕЩАЕМОСТИ")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(IronColors.textSecondary)

                        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(monthDays, id: \.epochDay) { item in
                                Text("\(item.dayNumber)")
                                    .font(.system(size: 12, weight: item.visited ? .bold : .regular))
                                    .foregroundStyle(item.workedOut ? IronColors.limeButtonFg : (item.visited ? IronColors.lime : IronColors.textSecondary))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(
                                        item.workedOut ? IronColors.limeButtonBg : (item.visited ? IronColors.limeBg : IronColors.bg),
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    )
                            }
                        }
                        .padding(.top, 12)
                    }

                    // Awards Grid
                    Text("НАГРАДЫ")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(IronColors.textSecondary)

                    let awardCols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                    LazyVGrid(columns: awardCols, spacing: 10) {
                        ForEach(store.awards) { award in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: award.symbol)
                                        .font(.system(size: 20))
                                        .foregroundStyle(award.unlocked ? IronColors.limeButtonFg : IronColors.textMuted)
                                        .frame(width: 36, height: 36)
                                        .background(award.unlocked ? IronColors.limeButtonBg : IronColors.surfaceElevated, in: Circle())
                                    Spacer()
                                    Text(award.progressText)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(award.unlocked ? IronColors.lime : IronColors.textMuted)
                                }
                                Text(IronL10n.t(award.titleKey, lang))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                Text(IronL10n.t(award.descKey, lang))
                                    .font(.system(size: 11))
                                    .foregroundStyle(IronColors.textSecondary)
                                    .lineLimit(2)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(award.unlocked ? IronColors.lime.opacity(0.45) : IronColors.divider.opacity(0.6), lineWidth: 1)
                            )
                            .opacity(award.unlocked ? 1.0 : 0.72)
                        }
                    }
                }
                .padding(20)
            }
            .background(IronColors.bg)
            .navigationTitle(IronL10n.t("checker_title", lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

struct WorkoutHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore

    @State private var expandedSessionId: Int64?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if store.snapshot.sessions.isEmpty {
                        IronCard {
                            Text("История тренировок пока пуста. Заверши первую тренировку — здесь появятся все подходы и объём.")
                                .font(.system(size: 14))
                                .foregroundStyle(IronColors.textSecondary)
                        }
                    } else {
                        ForEach(store.snapshot.sessions) { session in
                            let isExpanded = expandedSessionId == session.id
                            IronCard {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        expandedSessionId = isExpanded ? nil : session.id
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(session.splitTitle)
                                                .font(.system(size: 17, weight: .bold))
                                                .foregroundStyle(IronColors.textPrimary)
                                            let dateStr = Date(timeIntervalSince1970: Double(session.startedAtEpochMs) / 1000.0)
                                                .formatted(date: .abbreviated, time: .shortened)
                                            let dispVol = IronL10n.displayWeightValue(session.totalVolumeKg, unit: store.weightUnit)
                                            Text("\(dateStr) · \(IronFormatters.durationMmSs(session.durationSec)) · \(IronFormatters.spacedInt(Int(dispVol.rounded()))) \(store.weightUnit.symbol(lang: store.lang))")
                                                .font(.system(size: 12))
                                                .foregroundStyle(IronColors.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(IronColors.textMuted)
                                    }
                                }
                                .buttonStyle(.plain)

                                if isExpanded && !session.details.isEmpty {
                                    VStack(spacing: 8) {
                                        ForEach(session.details) { detail in
                                            VStack(alignment: .leading, spacing: 4) {
                                                HStack {
                                                    Text(detail.exerciseName)
                                                        .font(.system(size: 14, weight: .bold))
                                                        .foregroundStyle(IronColors.textPrimary)
                                                    Spacer()
                                                    if detail.isNewPr {
                                                        IronPillBadge(text: "PR")
                                                    }
                                                }
                                                let setsLine = detail.sets.map {
                                                    "\(IronL10n.formatWeight($0.weightKg, unit: store.weightUnit, lang: store.lang, includeUnit: false))×\($0.reps)"
                                                }.joined(separator: "  ·  ")
                                                Text(setsLine)
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(IronColors.textSecondary)
                                            }
                                            .padding(10)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(IronColors.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                    }
                                    .padding(.top, 12)
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(IronColors.bg)
            .navigationTitle(IronL10n.t("history", store.lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}
