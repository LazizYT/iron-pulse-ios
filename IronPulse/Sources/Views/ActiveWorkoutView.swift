import SwiftUI
import UIKit

struct ActiveWorkoutView: View {
    let store: IronStore
    let audioManager: WorkoutAudioManager
    let liveActivity: LiveActivityManager
    let launchTarget: WorkoutLaunchTarget
    let onFinish: (_ splitTitle: String, _ splitIndex: Int, _ dayIndex: Int?, _ durationSec: Int, _ exercises: [ActiveWorkoutExercise]) -> Void
    let onPauseAndExit: (_ draft: PausedWorkoutDraft) -> Void
    let onDiscard: () -> Void

    private let splitTitle: String
    private let splitIndex: Int
    private let dayIndex: Int?
    private let startedAtMs: Int64

    @State private var exercises: [ActiveWorkoutExercise]
    @State private var elapsedSec: Int
    @State private var restSecondsLeft: Int = 0
    @State private var restRunning: Bool = false
    @State private var showExitDialog: Bool = false

    @State private var editingWeightTarget: (exIndex: Int, setIndex: Int)?
    @State private var editingWeightText: String = ""

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(
        store: IronStore,
        audioManager: WorkoutAudioManager,
        liveActivity: LiveActivityManager,
        launchTarget: WorkoutLaunchTarget,
        onFinish: @escaping (_ splitTitle: String, _ splitIndex: Int, _ dayIndex: Int?, _ durationSec: Int, _ exercises: [ActiveWorkoutExercise]) -> Void,
        onPauseAndExit: @escaping (_ draft: PausedWorkoutDraft) -> Void,
        onDiscard: @escaping () -> Void
    ) {
        self.store = store
        self.audioManager = audioManager
        self.liveActivity = liveActivity
        self.launchTarget = launchTarget
        self.onFinish = onFinish
        self.onPauseAndExit = onPauseAndExit
        self.onDiscard = onDiscard

        switch launchTarget {
        case .fresh(let planned):
            self.splitTitle = planned.splitTitle
            self.splitIndex = planned.splitIndex
            self.dayIndex = planned.dayIndex
            self.startedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
            _elapsedSec = State(initialValue: 0)
            _exercises = State(initialValue: planned.exercises.map { ex in
                let sets = (1...max(1, ex.targetSets)).map { idx in
                    ActiveSetState(
                        setNumber: idx,
                        weightKg: ex.currentWorkingWeightKg,
                        reps: ex.targetRepsMax,
                        completed: false
                    )
                }
                return ActiveWorkoutExercise(exercise: ex, sets: sets)
            })
        case .resume(let draft):
            self.splitTitle = draft.splitTitle
            self.splitIndex = draft.splitIndex
            self.dayIndex = draft.dayIndex
            self.startedAtMs = draft.startedAtMs
            _elapsedSec = State(initialValue: draft.elapsedSec)
            _exercises = State(initialValue: draft.exercises)
        }
    }

    private var lang: AppLanguage { store.lang }
    private var unit: WeightUnit { store.weightUnit }
    private var unitSymbol: String { unit.symbol(lang: lang) }

    private var completedSetsCount: Int {
        exercises.reduce(0) { acc, item in acc + item.sets.filter(\.completed).count }
    }

    private var totalSetsCount: Int {
        max(1, exercises.reduce(0) { $0 + $1.sets.count })
    }

    private var totalVolumeKg: Double {
        exercises.reduce(0.0) { acc, item in
            acc + item.sets.filter(\.completed).reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
        }
    }

    private var currentExerciseName: String {
        if let next = exercises.first(where: { $0.sets.contains { !$0.completed } }) {
            return next.exercise.name
        }
        return exercises.last?.exercise.name ?? splitTitle
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Button {
                    showExitDialog = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(IronColors.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(IronColors.surface, in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                VStack(spacing: 2) {
                    Text(splitTitle)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(IronColors.textPrimary)
                    let displayVol = IronL10n.displayWeightValue(totalVolumeKg, unit: unit)
                    Text("\(IronFormatters.durationMmSs(elapsedSec)) · \(IronFormatters.spacedInt(Int(displayVol.rounded()))) \(unitSymbol)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(IronColors.lime)
                }

                Spacer()

                IronPillBadge(text: "\(completedSetsCount)/\(totalSetsCount)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            if restRunning || restSecondsLeft > 0 {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "timer")
                            .foregroundStyle(IronColors.lime)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("ОТДЫХ")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IronColors.textSecondary)
                            Text(IronFormatters.durationMmSs(restSecondsLeft))
                                .font(.system(size: 19, weight: .heavy))
                                .foregroundStyle(IronColors.lime)
                        }
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        timerAdjustButton("-15с") { adjustRest(-15) }
                        timerAdjustButton("+30с") { adjustRest(30) }
                        timerAdjustButton("Сброс") {
                            restSecondsLeft = 0
                            restRunning = false
                            syncLiveActivity(restEnd: nil)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(IronColors.limeBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(IronColors.lime.opacity(0.4), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }

            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { exIdx, item in
                        exerciseCard(exIdx: exIdx, item: item)
                    }
                }
                .padding(16)
            }

            if audioManager.currentTrack != nil && !audioManager.isMiniPlayerDismissed {
                MiniPlayerBarView(
                    audioManager: audioManager,
                    tracks: store.snapshot.tracks,
                    onOpenMusic: {}
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }

            // Sticky bottom finish CTA
            VStack {
                Button {
                    onFinish(splitTitle, splitIndex, dayIndex, elapsedSec, exercises)
                } label: {
                    Text(IronL10n.t("finish_workout", lang))
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(IronColors.limeButtonFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(IronColors.bg)
        }
        .background(IronColors.bg.ignoresSafeArea())
        .onAppear {
            liveActivity.start(
                splitTitle: splitTitle,
                currentExerciseName: currentExerciseName,
                completedSets: completedSetsCount,
                totalSets: totalSetsCount,
                weightUnit: unitSymbol
            )
        }
        .onReceive(ticker) { _ in
            elapsedSec += 1
            if restRunning && restSecondsLeft > 0 {
                restSecondsLeft -= 1
                if restSecondsLeft == 0 {
                    restRunning = false
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    syncLiveActivity(restEnd: nil)
                }
            }
        }
        .confirmationDialog(IronL10n.t("exit_workout_title", lang), isPresented: $showExitDialog, titleVisibility: .visible) {
            Button(IronL10n.t("pause_and_exit", lang)) {
                let draft = makeDraft()
                syncLiveActivity(restEnd: nil, isPaused: true)
                onPauseAndExit(draft)
            }
            Button(IronL10n.t("continue_btn", lang), role: .cancel) {}
            Button(IronL10n.t("discard_cta", lang), role: .destructive, action: onDiscard)
        } message: {
            Text("Прогресс можно сохранить и продолжить позже с этого же места.")
        }
        .alert("Вес подхода (\(unitSymbol))", isPresented: Binding(
            get: { editingWeightTarget != nil },
            set: { if !$0 { editingWeightTarget = nil } }
        )) {
            TextField("Вес", text: $editingWeightText)
                .keyboardType(.decimalPad)
            Button("Отмена", role: .cancel) { editingWeightTarget = nil }
            Button("Ок") {
                if let target = editingWeightTarget,
                   let parsed = Double(editingWeightText.replacingOccurrences(of: ",", with: ".")) {
                    let kg = IronL10n.kgFromDisplay(min(1300, max(0, parsed)), unit: unit)
                    exercises[target.exIndex].sets[target.setIndex].weightKg = kg
                    persistDraft()
                }
                editingWeightTarget = nil
            }
        }
    }

    private func exerciseCard(exIdx: Int, item: ActiveWorkoutExercise) -> some View {
        let ex = item.exercise
        let stepKg = IronL10n.weightStepKg(for: unit)
        return IronCard {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ex.name)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(IronColors.textPrimary)
                    Text("Цель: \(ex.targetSets)×\(ex.targetRepsMin)–\(ex.targetRepsMax) · PR \(IronL10n.formatWeight(ex.prWeightKg, unit: unit, lang: lang))")
                        .font(.system(size: 12))
                        .foregroundStyle(IronColors.textSecondary)
                }
                Spacer()
                IronPillBadge(text: IronL10n.formatWeight(ex.currentWorkingWeightKg, unit: unit, lang: lang))
            }

            VStack(spacing: 8) {
                ForEach(Array(item.sets.enumerated()), id: \.element.id) { setIdx, set in
                    HStack(spacing: 6) {
                        Text("#\(set.setNumber)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(set.completed ? IronColors.lime : IronColors.textSecondary)
                            .frame(width: 24, alignment: .leading)

                        HStack(spacing: 4) {
                            stepperButton(symbol: "minus") {
                                exercises[exIdx].sets[setIdx].weightKg = max(0, set.weightKg - stepKg)
                                persistDraft()
                            }
                            Button {
                                editingWeightText = IronL10n.formatWeight(set.weightKg, unit: unit, lang: lang, includeUnit: false)
                                editingWeightTarget = (exIdx, setIdx)
                            } label: {
                                Text(IronL10n.formatWeight(set.weightKg, unit: unit, lang: lang))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                    .frame(minWidth: 52)
                            }
                            .buttonStyle(.plain)
                            stepperButton(symbol: "plus") {
                                exercises[exIdx].sets[setIdx].weightKg = min(600, set.weightKg + stepKg)
                                persistDraft()
                            }
                        }

                        Spacer(minLength: 2)

                        HStack(spacing: 4) {
                            stepperButton(symbol: "minus") {
                                exercises[exIdx].sets[setIdx].reps = max(0, set.reps - 1)
                                persistDraft()
                            }
                            Text("\(set.reps)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(IronColors.textPrimary)
                                .frame(minWidth: 22)
                            stepperButton(symbol: "plus") {
                                exercises[exIdx].sets[setIdx].reps = min(100, set.reps + 1)
                                persistDraft()
                            }
                        }

                        Button {
                            let next = !set.completed
                            exercises[exIdx].sets[setIdx].completed = next
                            if next {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                restSecondsLeft = 90
                                restRunning = true
                                syncLiveActivity(restEnd: Date().addingTimeInterval(90))
                            } else {
                                syncLiveActivity(restEnd: restRunning ? Date().addingTimeInterval(TimeInterval(restSecondsLeft)) : nil)
                            }
                            persistDraft()
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(set.completed ? IronColors.limeButtonFg : IronColors.textSecondary)
                                .frame(width: 38, height: 38)
                                .background(set.completed ? IronColors.limeButtonBg : IronColors.surfaceElevated, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        set.completed ? IronColors.limeBg.opacity(0.75) : IronColors.bg,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
            }
            .padding(.top, 12)

            Button {
                let last = exercises[exIdx].sets.last
                exercises[exIdx].sets.append(
                    ActiveSetState(
                        setNumber: exercises[exIdx].sets.count + 1,
                        weightKg: last?.weightKg ?? ex.currentWorkingWeightKg,
                        reps: last?.reps ?? ex.targetRepsMax,
                        completed: false
                    )
                )
                persistDraft()
                syncLiveActivity(restEnd: restRunning ? Date().addingTimeInterval(TimeInterval(restSecondsLeft)) : nil)
            } label: {
                Label("Добавить подход", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(IronColors.lime)
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
    }

    private func makeDraft() -> PausedWorkoutDraft {
        PausedWorkoutDraft(
            splitTitle: splitTitle,
            splitIndex: splitIndex,
            dayIndex: dayIndex,
            startedAtMs: startedAtMs,
            pausedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            elapsedSec: elapsedSec,
            exercises: exercises
        )
    }

    private func persistDraft() {
        store.savePausedWorkout(makeDraft())
    }

    private func syncLiveActivity(restEnd: Date?, isPaused: Bool = false) {
        liveActivity.update(
            currentExerciseName: currentExerciseName,
            completedSets: completedSetsCount,
            totalSets: totalSetsCount,
            restEndDate: restEnd,
            totalVolumeKg: IronL10n.displayWeightValue(totalVolumeKg, unit: unit),
            weightUnit: unitSymbol,
            isPaused: isPaused
        )
    }

    private func stepperButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(IronColors.textPrimary)
                .frame(width: 34, height: 34)
                .background(IronColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func timerAdjustButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(IronColors.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func adjustRest(_ delta: Int) {
        let next = min(600, max(0, restSecondsLeft + delta))
        restSecondsLeft = next
        restRunning = next > 0
        syncLiveActivity(restEnd: restRunning ? Date().addingTimeInterval(TimeInterval(next)) : nil)
    }
}

struct WorkoutSummarySheet: View {
    let summary: WorkoutSummary
    let store: IronStore
    let onDismiss: () -> Void

    var body: some View {
        let unit = store.weightUnit
        let lang = store.lang
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    IronPillBadge(text: "ТРЕНИРОВКА ЗАВЕРШЕНА")
                    Text(summary.splitTitle)
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundStyle(IronColors.textPrimary)

                    let dispVol = IronL10n.displayWeightValue(summary.totalVolumeKg, unit: unit)
                    Text("Объём: \(IronFormatters.spacedInt(Int(dispVol.rounded()))) \(unit.symbol(lang: lang)) · Подходов: \(summary.completedSets) · Время: \(IronFormatters.durationMmSs(summary.durationSec))")
                        .font(.system(size: 13))
                        .foregroundStyle(IronColors.textSecondary)

                    if summary.calorieBonusGranted > 0 {
                        IronPillBadge(text: "Бонус питания: +\(summary.calorieBonusGranted) ккал на сегодня")
                    }

                    ForEach(summary.progressions) { prog in
                        IronCard {
                            HStack {
                                Text(prog.exerciseName)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                Spacer()
                                if prog.isNewPr {
                                    IronPillBadge(text: "РЕКОРД \(IronL10n.formatWeight(prog.newPrKg, unit: unit, lang: lang))")
                                }
                            }
                            Text("\(prog.reason) → след. вес \(IronL10n.formatWeight(prog.newWorkingWeightKg, unit: unit, lang: lang))")
                                .font(.system(size: 12))
                                .foregroundStyle(IronColors.lime)
                                .padding(.top, 4)
                        }
                    }

                    Button(action: onDismiss) {
                        Text("Отлично")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(IronColors.limeButtonFg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .background(IronColors.bg)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { onDismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}
