import SwiftUI

struct OverviewView: View {
    let store: IronStore
    let profile: UserProfile
    let onOpenSettings: () -> Void
    let onOpenPlan: () -> Void
    let onViewAllRecords: () -> Void
    let onStartWorkout: (PlannedWorkout) -> Void
    let onResumeWorkout: (PausedWorkoutDraft) -> Void

    @State private var showProgressSheet = false
    @State private var showHistorySheet = false

    private var lang: AppLanguage { store.lang }

    private var dateSubtitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang.localeIdentifier)
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter.string(from: Date()).uppercased()
    }

    private var weeklyStats: WeeklyActivityStats {
        AdaptiveEngine.computeWeeklyStats(
            sessions: store.snapshot.sessions,
            mealEpochDays: Set(store.snapshot.meals.map(\.epochDay)),
            profileCreatedEpochDay: profile.createdEpochDay,
            todayEpochDay: IronFormatters.currentEpochDay()
        )
    }

    private var plannedWorkout: PlannedWorkout {
        store.nextPlannedWorkout
    }

    private var last7Days: [(epochDay: Int, label: String, visited: Bool, workedOut: Bool)] {
        let today = IronFormatters.currentEpochDay()
        let visitedSet = Set(store.snapshot.visitedEpochDays)
        let sessionSet = Set(store.snapshot.sessions.map(\.epochDay))
        let shorts = IronL10n.weekdaysShort(lang)
        return (-6...0).map { offset in
            let day = today + offset
            let date = IronFormatters.dateFromEpochDay(day)
            let wIdx = IronFormatters.mondayBasedWeekdayIndex(for: date)
            return (day, shorts[wIdx], visitedSet.contains(day), sessionSet.contains(day))
        }
    }

    private var streakProgress: Double {
        let goal = max(1, store.snapshot.streakGoalDays)
        return min(1.0, Double(store.attendanceStreakDays) / Double(goal))
    }

    private var unlockedAwardsCount: Int {
        store.awards.filter(\.unlocked).count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                IronBrandHeader(
                    subtitle: dateSubtitle,
                    title: IronL10n.t("overview_title", lang),
                    onSettings: onOpenSettings
                )

                HStack {
                    Text("\(IronL10n.t("hello", lang)), \(profile.name)!")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(IronColors.textPrimary)
                    Spacer()
                    IronPillBadge(text: "\(IronL10n.t("day_badge", lang)) \(weeklyStats.programDayNumber)")
                }

                // Paused workout resume banner
                if let paused = store.snapshot.pausedWorkout {
                    PausedWorkoutBannerCard(
                        draft: paused,
                        lang: lang,
                        onResume: { onResumeWorkout(paused) },
                        onDiscard: { store.discardPausedWorkout() }
                    )
                }

                // Activity card with History button
                IronCard {
                    HStack(spacing: 8) {
                        Text(IronL10n.t("activity_header", lang))
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(IronColors.textSecondary)
                        Spacer()
                        Button {
                            showHistorySheet = true
                        } label: {
                            HStack(spacing: 3) {
                                Text(IronL10n.t("history", lang))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(IronColors.lime)
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                    }

                    HStack {
                        let wCount = weeklyStats.workoutsThisWeek
                        let wLabel = (1...9).contains(wCount) ? "0\(wCount)" : "\(wCount)"
                        kpiCell(value: wLabel, label: IronL10n.t("workouts_label", lang), color: IronColors.lime)
                        Spacer()
                        let displayVol = IronL10n.displayWeightValue(weeklyStats.weeklyVolumeKg, unit: store.weightUnit)
                        kpiCell(
                            value: IronFormatters.spacedInt(Int(displayVol.rounded())),
                            label: "\(store.weightUnit.symbol(lang: lang)) \(IronL10n.t("volume_label", lang))",
                            color: IronColors.textPrimary
                        )
                        Spacer()
                        kpiCell(
                            value: "\(store.attendanceStreakDays)",
                            label: IronL10n.t("streak_label", lang),
                            color: IronColors.textPrimary
                        )
                    }
                    .padding(.top, 14)
                }

                // Attendance checker + Streak Goal + Awards preview
                Button {
                    showProgressSheet = true
                } label: {
                    IronCard {
                        HStack {
                            Label(IronL10n.t("checker_title", lang), systemImage: "flame.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(IronColors.textPrimary)
                            Spacer()
                            IronPillBadge(text: "\(unlockedAwardsCount)/\(store.awards.count) \(IronL10n.t("awards_label", lang))")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(IronColors.textMuted)
                        }

                        HStack(spacing: 6) {
                            ForEach(last7Days, id: \.epochDay) { item in
                                VStack(spacing: 6) {
                                    Text(item.label)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(item.visited ? IronColors.textPrimary : IronColors.textMuted)
                                    ZStack {
                                        Circle()
                                            .fill(item.workedOut ? IronColors.limeButtonBg : (item.visited ? IronColors.limeBg : IronColors.surfaceElevated))
                                            .frame(width: 34, height: 34)
                                        if item.workedOut {
                                            Image(systemName: "dumbbell.fill")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(IronColors.limeButtonFg)
                                        } else if item.visited {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(IronColors.lime)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.top, 14)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(store.attendanceStreakDays) / \(store.snapshot.streakGoalDays) \(IronL10n.t("streak_label", lang))")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(IronColors.textSecondary)
                                Spacer()
                                Text("\(Int((streakProgress * 100).rounded()))%")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(IronColors.lime)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(IronColors.surfaceElevated)
                                    Capsule()
                                        .fill(IronColors.limeButtonBg)
                                        .frame(width: geo.size.width * streakProgress)
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(.top, 14)
                    }
                }
                .buttonStyle(.plain)

                // Personal records preview
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Text(IronL10n.t("personal_records", lang))
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(IronColors.textPrimary)
                        Spacer()
                        Button(action: onViewAllRecords) {
                            IronPillBadge(text: IronL10n.t("view_all", lang))
                        }
                        .buttonStyle(.plain)
                    }

                    let sorted = store.snapshot.exercises.sorted { $0.sortOrder < $1.sortOrder }
                    if let top = sorted.first {
                        Text(top.name.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(IronColors.textSecondary)
                            .padding(.top, 2)

                        HStack(spacing: 10) {
                            Text(IronL10n.formatWeight(top.prWeightKg, unit: store.weightUnit, lang: lang))
                                .font(.system(size: 28, weight: .heavy))
                                .foregroundStyle(IronColors.textPrimary)
                            if top.prDeltaKg > 0 {
                                IronPillBadge(text: "+\(IronL10n.formatWeight(top.prDeltaKg, unit: store.weightUnit, lang: lang))")
                            }
                        }

                        ForEach(sorted.dropFirst().prefix(2)) { ex in
                            Button(action: onViewAllRecords) {
                                HStack {
                                    Text(ex.name)
                                        .font(.system(size: 15))
                                        .foregroundStyle(IronColors.textSecondary)
                                    Spacer()
                                    Text(IronL10n.formatWeight(ex.prWeightKg, unit: store.weightUnit, lang: lang))
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(IronColors.lime)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Next workout card linked to weekly plan
                IronCard {
                    HStack {
                        IronPillBadge(text: IronL10n.t("next_workout", lang))
                        Spacer()
                        Button(action: onOpenPlan) {
                            HStack(spacing: 3) {
                                Text(IronL10n.t("open_plan", lang))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(IronColors.textSecondary)
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(alignment: .firstTextBaseline) {
                        Text(plannedWorkout.splitTitle)
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(IronColors.textPrimary)
                        Spacer()
                        Text(plannedWorkout.estimatedDurationLabel)
                            .font(.system(size: 12))
                            .foregroundStyle(IronColors.textSecondary)
                    }
                    .padding(.top, 12)

                    Text(plannedWorkout.exercises.map(\.name).joined(separator: " · "))
                        .font(.system(size: 14))
                        .foregroundStyle(IronColors.textSecondary)
                        .padding(.top, 6)

                    Button {
                        onStartWorkout(plannedWorkout)
                    } label: {
                        Text(IronL10n.t("start_workout", lang))
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(IronColors.limeButtonFg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(plannedWorkout.exercises.isEmpty)
                    .padding(.top, 16)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 92)
        }
        .background(IronColors.bg)
        .sheet(isPresented: $showProgressSheet) {
            ProgressAwardsSheet(store: store)
        }
        .sheet(isPresented: $showHistorySheet) {
            WorkoutHistorySheet(store: store)
        }
    }

    private func kpiCell(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(IronColors.textSecondary)
        }
    }
}

struct PausedWorkoutBannerCard: View {
    let draft: PausedWorkoutDraft
    let lang: AppLanguage
    let onResume: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                IronPillBadge(
                    text: IronL10n.t("paused_banner_badge", lang),
                    textColor: IronColors.amber,
                    bgColor: IronColors.amberBg
                )
                Spacer()
                Text(IronFormatters.durationMmSs(draft.elapsedSec))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(IronColors.amber)
            }

            Text(draft.splitTitle)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(IronColors.textPrimary)

            Text("\(draft.completedSets) / \(draft.totalSets)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(IronColors.textSecondary)

            HStack(spacing: 10) {
                Button(action: onResume) {
                    Text(IronL10n.t("resume_cta", lang))
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(IronColors.limeButtonFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onDiscard) {
                    Text(IronL10n.t("discard_cta", lang))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(IronColors.danger)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(IronColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(IronColors.amber.opacity(0.6), lineWidth: 1.5)
        )
    }
}
