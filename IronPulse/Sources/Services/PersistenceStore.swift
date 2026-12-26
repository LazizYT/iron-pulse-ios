import AVFoundation
import Foundation
import Observation
import SwiftUI
import UIKit
import UserNotifications

@Observable
final class IronStore {
    private(set) var snapshot: IronAppSnapshot
    var toastMessage: String?
    var avatarImage: UIImage?

    private let fileURL: URL
    private let audioDirectoryURL: URL
    private let avatarURL: URL

    var lastTrackTitle: String?
    var lastTrackArtist: String?
    var lastIsPlaying: Bool = false

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = docs.appendingPathComponent("iron_pulse_state.json")
        self.audioDirectoryURL = docs.appendingPathComponent("Audio", isDirectory: true)
        self.avatarURL = docs.appendingPathComponent("avatar.jpg")
        try? FileManager.default.createDirectory(at: audioDirectoryURL, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(IronAppSnapshot.self, from: data) {
            var loaded = decoded
            loaded.version = 3
            if loaded.weeklyPlan.isEmpty && !loaded.exercises.isEmpty {
                loaded.weeklyPlan = AdaptiveEngine.defaultWeeklyPlan(exercises: loaded.exercises)
            }
            if loaded.workoutSets.isEmpty && !loaded.exercises.isEmpty {
                loaded.workoutSets = AdaptiveEngine.defaultWorkoutSets(exercises: loaded.exercises)
            }
            // Drop any legacy bundled tracks with missing local files
            loaded.tracks = loaded.tracks.filter { !$0.fileName.isEmpty }
            self.snapshot = loaded
        } else {
            self.snapshot = IronAppSnapshot()
        }

        if let imgData = try? Data(contentsOf: avatarURL) {
            self.avatarImage = UIImage(data: imgData)
        }
        recordTodayVisited()
        syncWidgetSnapshot()
    }

    // MARK: - Convenience computed properties

    var lang: AppLanguage { snapshot.settings.language }
    var weightUnit: WeightUnit { snapshot.settings.weightUnit }
    var heightUnit: HeightUnit { snapshot.settings.heightUnit }

    var preferredColorScheme: ColorScheme? {
        switch snapshot.settings.theme {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }

    var attendanceStreakDays: Int {
        AdaptiveEngine.computeAttendanceStreak(
            visitedDays: Set(snapshot.visitedEpochDays),
            sessionDays: Set(snapshot.sessions.map(\.epochDay)),
            todayEpochDay: IronFormatters.currentEpochDay()
        )
    }

    var awards: [AwardStatus] {
        AdaptiveEngine.evaluateAwards(
            streakDays: attendanceStreakDays,
            sessions: snapshot.sessions,
            exercises: snapshot.exercises
        )
    }

    var nextPlannedWorkout: PlannedWorkout {
        let todayIdx = IronFormatters.mondayBasedWeekdayIndex()
        let todayEpoch = IronFormatters.currentEpochDay()
        if let day = AdaptiveEngine.nextScheduledPlanDay(
            plan: snapshot.weeklyPlan,
            todayWeekdayIndex: todayIdx,
            todayEpochDay: todayEpoch
        ) {
            return AdaptiveEngine.buildWorkout(from: day, exercises: snapshot.exercises)
        }
        if let profile = snapshot.profile {
            return AdaptiveEngine.buildNextWorkout(profile: profile, exercises: snapshot.exercises)
        }
        return PlannedWorkout(splitTitle: "Тренировка", splitIndex: 0, dayIndex: nil, estimatedDurationLabel: "45–60 мин", exercises: [])
    }

    private func nextId() -> Int64 {
        snapshot.nextId += 1
        return snapshot.nextId
    }

    private func persist() {
        snapshot.version = 3
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
        syncWidgetSnapshot()
    }

    func recordTodayVisited() {
        let today = IronFormatters.currentEpochDay()
        if !snapshot.visitedEpochDays.contains(today) {
            snapshot.visitedEpochDays.append(today)
            if snapshot.visitedEpochDays.count > 400 {
                snapshot.visitedEpochDays = Array(snapshot.visitedEpochDays.sorted().suffix(400))
            }
            persist()
        }
    }

    func setStreakGoalDays(_ days: Int) {
        snapshot.streakGoalDays = max(3, min(90, days))
        persist()
    }

    // MARK: - Onboarding & Demo

    func completeOnboarding(name: String, bodyWeightKg: Double, heightCm: Double, goal: FitnessGoal) {
        let today = IronFormatters.currentEpochDay()
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let targets = AdaptiveEngine.calculateBaseTargets(bodyWeightKg: bodyWeightKg, goal: goal)
        func w(_ ratio: Double) -> Double {
            max(20.0, AdaptiveEngine.roundToPlate(bodyWeightKg * ratio, step: 2.5))
        }

        let defs: [(String, ExerciseCategory, SplitTag, Bool, Double, Double, Int, Int, Int, Int)] = [
            ("Становая тяга", .lower, .pull, true, w(1.25), w(1.05), 3, 5, 6, 1),
            ("Жим лёжа", .upper, .push, true, w(0.95), w(0.80), 3, 6, 8, 2),
            ("Приседания", .lower, .legs, true, w(1.10), w(0.95), 3, 6, 8, 3),
            ("Жим ногами", .lower, .legs, true, w(1.80), w(1.50), 3, 8, 10, 4),
            ("Жим над головой", .upper, .push, true, w(0.55), w(0.45), 3, 6, 8, 5),
            ("Выпады", .lower, .legs, false, w(0.50), w(0.40), 3, 8, 10, 6),
            ("Тяга штанги в наклоне", .upper, .pull, false, w(0.80), w(0.70), 3, 8, 10, 7),
            ("Подтягивания", .upper, .pull, false, 15.0, 10.0, 3, 6, 8, 8),
            ("Жим гантелей на наклонной", .upper, .push, false, w(0.35), w(0.30), 3, 8, 10, 9),
            ("Подъём на бицепс", .upper, .pull, false, w(0.40), w(0.32), 3, 8, 12, 10),
        ]

        var exercises: [Exercise] = []
        var prs: [PrEntry] = []
        for (exName, cat, tag, isCore, prW, workW, sets, rMin, rMax, sort) in defs {
            let exId = nextId()
            exercises.append(Exercise(
                id: exId, name: exName, category: cat, splitTag: tag, isCore: isCore,
                prWeightKg: prW, prDeltaKg: 0, currentWorkingWeightKg: workW,
                targetSets: sets, targetRepsMin: rMin, targetRepsMax: rMax, stallCount: 0, sortOrder: sort
            ))
            prs.append(PrEntry(
                id: nextId(), exerciseId: exId, weightKg: prW, reps: rMin,
                estimated1RmKg: AdaptiveEngine.calculateEpley1RM(weightKg: prW, reps: rMin),
                recordedAtEpochMs: nowMs
            ))
        }

        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        snapshot.profile = UserProfile(
            name: cleanName.isEmpty ? "Атлет" : cleanName,
            bodyWeightKg: bodyWeightKg,
            heightCm: heightCm,
            avatarFileName: nil,
            goal: goal,
            splitType: .ppl,
            createdEpochDay: today,
            nextSplitIndex: 0,
            targetCalories: targets.calories,
            targetProteinG: targets.proteinG,
            targetFatG: targets.fatG,
            targetCarbsG: targets.carbsG,
            trainingDayBonusEnabled: true,
            onboardingCompleted: true
        )
        snapshot.exercises = exercises
        snapshot.prHistory = prs
        snapshot.workoutSets = AdaptiveEngine.defaultWorkoutSets(exercises: exercises)
        snapshot.weeklyPlan = AdaptiveEngine.defaultWeeklyPlan(exercises: exercises)
        snapshot.sessions = []
        snapshot.pausedWorkout = nil
        snapshot.meals = []
        snapshot.favoriteMeals = []
        snapshot.recentMeals = []
        snapshot.visitedEpochDays = [today]
        persist()
    }

    /// Clean demo showcase: ZERO hardcoded meals, ZERO built-in audio tracks.
    func loadDemoShowcase() {
        let today = IronFormatters.currentEpochDay()
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        snapshot.profile = UserProfile(
            name: "Алекс",
            bodyWeightKg: 80,
            heightCm: 180,
            avatarFileName: nil,
            goal: .bulk,
            splitType: .ppl,
            createdEpochDay: today - 11,
            nextSplitIndex: 0,
            targetCalories: 2400,
            targetProteinG: 150,
            targetFatG: 70,
            targetCarbsG: 250,
            trainingDayBonusEnabled: true,
            onboardingCompleted: true
        )

        let demoDefs: [(String, ExerciseCategory, SplitTag, Bool, Double, Double, Double, Int, Int, Int, Int)] = [
            ("Становая тяга", .lower, .pull, true, 160, 5, 145, 3, 5, 6, 1),
            ("Жим лёжа", .upper, .push, true, 100, 2.5, 90, 3, 6, 8, 2),
            ("Приседания", .lower, .legs, true, 120, 5, 110, 3, 6, 8, 3),
            ("Жим ногами", .lower, .legs, true, 240, 10, 210, 3, 8, 10, 4),
            ("Жим над головой", .upper, .push, true, 55, 2.5, 50, 3, 6, 8, 5),
            ("Выпады", .lower, .legs, false, 60, 0, 50, 3, 8, 10, 6),
            ("Тяга штанги в наклоне", .upper, .pull, false, 85, 2.5, 75, 3, 8, 10, 7),
            ("Подтягивания с весом", .upper, .pull, false, 20, 0, 15, 3, 6, 8, 8),
            ("Жим гантелей на наклонной", .upper, .push, false, 36, 0, 32.5, 3, 8, 10, 9),
            ("Подъём на бицепс", .upper, .pull, false, 40, 0, 35, 3, 8, 12, 10),
        ]

        var exercises: [Exercise] = []
        var prs: [PrEntry] = []
        for (exName, cat, tag, isCore, prW, delta, workW, sets, rMin, rMax, sort) in demoDefs {
            let exId = nextId()
            exercises.append(Exercise(
                id: exId, name: exName, category: cat, splitTag: tag, isCore: isCore,
                prWeightKg: prW, prDeltaKg: delta, currentWorkingWeightKg: workW,
                targetSets: sets, targetRepsMin: rMin, targetRepsMax: rMax, stallCount: 0, sortOrder: sort
            ))
            if delta > 0 {
                let basePr = max(20, prW - delta)
                prs.append(PrEntry(
                    id: nextId(), exerciseId: exId, weightKg: basePr, reps: rMin,
                    estimated1RmKg: AdaptiveEngine.calculateEpley1RM(weightKg: basePr, reps: rMin),
                    recordedAtEpochMs: nowMs - 6 * 86_400_000
                ))
            }
            prs.append(PrEntry(
                id: nextId(), exerciseId: exId, weightKg: prW, reps: rMin,
                estimated1RmKg: AdaptiveEngine.calculateEpley1RM(weightKg: prW, reps: rMin),
                recordedAtEpochMs: nowMs - 86_400_000
            ))
        }

        snapshot.exercises = exercises
        snapshot.prHistory = prs
        snapshot.workoutSets = AdaptiveEngine.defaultWorkoutSets(exercises: exercises)
        snapshot.weeklyPlan = AdaptiveEngine.defaultWeeklyPlan(exercises: exercises)
        snapshot.sessions = [
            WorkoutSession(
                id: nextId(),
                splitTitle: "Грудь и плечи",
                splitIndex: 1,
                startedAtEpochMs: nowMs - 86_400_000,
                durationSec: 3120,
                totalVolumeKg: 3240,
                epochDay: today - 1,
                details: [
                    CompletedExerciseDetail(
                        id: UUID().uuidString,
                        exerciseName: "Жим лёжа",
                        sets: [CompletedSetRecord(weightKg: 90, reps: 8), CompletedSetRecord(weightKg: 90, reps: 8), CompletedSetRecord(weightKg: 90, reps: 7)],
                        volumeKg: 2070,
                        isNewPr: true
                    ),
                    CompletedExerciseDetail(
                        id: UUID().uuidString,
                        exerciseName: "Жим над головой",
                        sets: [CompletedSetRecord(weightKg: 50, reps: 8), CompletedSetRecord(weightKg: 50, reps: 8), CompletedSetRecord(weightKg: 50, reps: 7)],
                        volumeKg: 1150,
                        isNewPr: false
                    ),
                ]
            ),
            WorkoutSession(
                id: nextId(),
                splitTitle: "День ног",
                splitIndex: 0,
                startedAtEpochMs: nowMs - 3 * 86_400_000,
                durationSec: 3420,
                totalVolumeKg: 4860,
                epochDay: today - 3,
                details: [
                    CompletedExerciseDetail(
                        id: UUID().uuidString,
                        exerciseName: "Приседания",
                        sets: [CompletedSetRecord(weightKg: 110, reps: 8), CompletedSetRecord(weightKg: 110, reps: 8), CompletedSetRecord(weightKg: 110, reps: 8)],
                        volumeKg: 2640,
                        isNewPr: true
                    ),
                ]
            ),
            WorkoutSession(
                id: nextId(),
                splitTitle: "Спина и руки",
                splitIndex: 2,
                startedAtEpochMs: nowMs - 5 * 86_400_000,
                durationSec: 3000,
                totalVolumeKg: 2980,
                epochDay: today - 5,
                details: [
                    CompletedExerciseDetail(
                        id: UUID().uuidString,
                        exerciseName: "Становая тяга",
                        sets: [CompletedSetRecord(weightKg: 145, reps: 6), CompletedSetRecord(weightKg: 145, reps: 6), CompletedSetRecord(weightKg: 145, reps: 5)],
                        volumeKg: 2465,
                        isNewPr: true
                    ),
                ]
            ),
        ]

        // 6-day attendance streak so user sees checker progress clearly
        snapshot.visitedEpochDays = (0...5).map { today - $0 }
        // Keep meals & tracks strictly empty (zero hardcoded meals / built-in tracks)
        snapshot.meals = []
        snapshot.favoriteMeals = []
        snapshot.recentMeals = []
        snapshot.pausedWorkout = nil
        persist()
        toastMessage = "Демо-данные загружены"
    }

    // MARK: - Profile, Avatar & Settings

    func updateProfile(_ updated: UserProfile) {
        snapshot.profile = updated
        persist()
        toastMessage = "Профиль обновлён"
    }

    func saveAvatarData(_ data: Data) {
        guard let image = UIImage(data: data),
              let jpeg = image.jpegData(compressionQuality: 0.82) else { return }
        try? jpeg.write(to: avatarURL, options: .atomic)
        avatarImage = UIImage(data: jpeg)
        if var p = snapshot.profile {
            p.avatarFileName = "avatar.jpg"
            snapshot.profile = p
            persist()
        }
    }

    func removeAvatar() {
        try? FileManager.default.removeItem(at: avatarURL)
        avatarImage = nil
        if var p = snapshot.profile {
            p.avatarFileName = nil
            snapshot.profile = p
            persist()
        }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&snapshot.settings)
        persist()
    }

    func scheduleWorkoutReminder() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["iron_pulse_daily_reminder"])

        guard snapshot.settings.remindersEnabled else {
            return
        }

        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            guard granted, let self else { return }
            let content = UNMutableNotificationContent()
            content.title = "IRON — PULSE"
            content.body = self.lang == .en
                ? "Time for your workout! Let's get stronger."
                : "Время тренировки! Зайди в план и начни сет."
            content.sound = .default

            var comps = DateComponents()
            comps.hour = self.snapshot.settings.reminderHour
            comps.minute = self.snapshot.settings.reminderMinute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(identifier: "iron_pulse_daily_reminder", content: content, trigger: trigger)
            center.add(req)
        }
    }

    // MARK: - Weekly Plan & Workout Sets

    func updatePlanDay(_ day: WeeklyPlanDay) {
        if let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == day.id }) {
            snapshot.weeklyPlan[idx] = day
        } else {
            snapshot.weeklyPlan.append(day)
            snapshot.weeklyPlan.sort { $0.id < $1.id }
        }
        persist()
    }

    func addExerciseToPlanDay(dayIndex: Int, item: PlannedExerciseItem) {
        guard let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == dayIndex }) else { return }
        snapshot.weeklyPlan[idx].isRestDay = false
        if snapshot.weeklyPlan[idx].title == "День отдыха" {
            snapshot.weeklyPlan[idx].title = "Тренировка"
        }
        snapshot.weeklyPlan[idx].exercises.append(item)
        snapshot.weeklyPlan[idx].estimatedMinutes = max(25, snapshot.weeklyPlan[idx].exercises.reduce(0) { $0 + $1.sets } * 4)
        persist()
    }

    func removeExerciseFromPlanDay(dayIndex: Int, itemId: String) {
        guard let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == dayIndex }) else { return }
        snapshot.weeklyPlan[idx].exercises.removeAll { $0.id == itemId }
        if snapshot.weeklyPlan[idx].exercises.isEmpty {
            snapshot.weeklyPlan[idx].isRestDay = true
            snapshot.weeklyPlan[idx].title = "День отдыха"
            snapshot.weeklyPlan[idx].estimatedMinutes = 0
        }
        persist()
    }

    func makePlanDayRest(dayIndex: Int) {
        guard let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == dayIndex }) else { return }
        snapshot.weeklyPlan[idx].isRestDay = true
        snapshot.weeklyPlan[idx].title = "День отдыха"
        snapshot.weeklyPlan[idx].exercises = []
        snapshot.weeklyPlan[idx].estimatedMinutes = 0
        persist()
    }

    func saveWeeklyPlan() {
        persist()
        toastMessage = IronL10n.t("plan_saved", lang)
    }

    func applySetToDay(setId: String, dayIndex: Int) {
        guard let template = snapshot.workoutSets.first(where: { $0.id == setId }),
              let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == dayIndex }) else { return }
        snapshot.weeklyPlan[idx].title = template.name
        snapshot.weeklyPlan[idx].isRestDay = false
        snapshot.weeklyPlan[idx].estimatedMinutes = max(30, template.estimatedMinutes)
        snapshot.weeklyPlan[idx].exercises = template.exercises.map { ex in
            PlannedExerciseItem(
                id: UUID().uuidString,
                exerciseId: ex.exerciseId,
                name: ex.name,
                sets: ex.sets,
                repsMin: ex.repsMin,
                repsMax: ex.repsMax,
                targetWeightKg: ex.targetWeightKg
            )
        }
        persist()
        toastMessage = "«\(template.name)» → \(IronL10n.weekdaysShort(lang)[dayIndex % 7])"
    }

    func saveWorkoutSet(_ template: WorkoutSetTemplate) {
        if let idx = snapshot.workoutSets.firstIndex(where: { $0.id == template.id }) {
            snapshot.workoutSets[idx] = template
        } else {
            snapshot.workoutSets.append(template)
        }
        persist()
        toastMessage = "Сет сохранён"
    }

    func deleteWorkoutSet(id: String) {
        snapshot.workoutSets.removeAll { $0.id == id }
        persist()
    }

    func cycleNextSplitDay() {
        guard var p = snapshot.profile else { return }
        let count = AdaptiveEngine.splitSlotCount(for: p.splitType)
        p.nextSplitIndex = (p.nextSplitIndex + 1) % count
        snapshot.profile = p
        persist()
    }

    // MARK: - Exercises & PRs

    func addExercise(name: String, category: ExerciseCategory, splitTag: SplitTag, prWeightKg: Double) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let exId = nextId()
        let sort = (snapshot.exercises.map(\.sortOrder).max() ?? 0) + 1
        let working = max(10.0, AdaptiveEngine.roundToPlate(prWeightKg * 0.82))
        snapshot.exercises.append(Exercise(
            id: exId, name: trimmed, category: category, splitTag: splitTag, isCore: true,
            prWeightKg: prWeightKg, prDeltaKg: 0, currentWorkingWeightKg: working,
            targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: sort
        ))
        snapshot.prHistory.append(PrEntry(
            id: nextId(), exerciseId: exId, weightKg: prWeightKg, reps: 1,
            estimated1RmKg: prWeightKg, recordedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
        ))
        persist()
        toastMessage = "Упражнение добавлено"
    }

    func logManualPr(exerciseId: Int64, weightKg: Double, reps: Int) {
        guard let idx = snapshot.exercises.firstIndex(where: { $0.id == exerciseId }) else { return }
        let est = AdaptiveEngine.calculateEpley1RM(weightKg: weightKg, reps: reps)
        if weightKg > snapshot.exercises[idx].prWeightKg {
            snapshot.exercises[idx].prDeltaKg = weightKg - snapshot.exercises[idx].prWeightKg
            snapshot.exercises[idx].prWeightKg = weightKg
        }
        snapshot.exercises[idx].currentWorkingWeightKg = max(
            snapshot.exercises[idx].currentWorkingWeightKg,
            AdaptiveEngine.roundToPlate(weightKg * 0.85)
        )
        snapshot.prHistory.append(PrEntry(
            id: nextId(), exerciseId: exerciseId, weightKg: weightKg, reps: reps,
            estimated1RmKg: est, recordedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
        ))
        persist()
        toastMessage = "Рекорд сохранён"
    }

    func deleteExercise(id: Int64) {
        snapshot.exercises.removeAll { $0.id == id }
        snapshot.prHistory.removeAll { $0.exerciseId == id }
        persist()
        toastMessage = "Упражнение удалено"
    }

    // MARK: - Paused Workout & Completion

    func savePausedWorkout(_ draft: PausedWorkoutDraft) {
        snapshot.pausedWorkout = draft
        persist()
    }

    func discardPausedWorkout() {
        snapshot.pausedWorkout = nil
        persist()
    }

    func finishWorkout(
        splitTitle: String,
        splitIndex: Int,
        dayIndex: Int?,
        durationSec: Int,
        activeExercises: [ActiveWorkoutExercise]
    ) -> WorkoutSummary {
        let today = IronFormatters.currentEpochDay()
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        var totalVol = 0.0
        var completedSets = 0
        var results: [ProgressionResult] = []
        var details: [CompletedExerciseDetail] = []

        for item in activeExercises {
            let done = item.sets.filter { $0.completed && $0.reps > 0 }
            completedSets += done.count
            let exVol = done.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
            totalVol += exVol

            let prog = AdaptiveEngine.evaluateProgression(
                exercise: item.exercise,
                completedSets: done.map { ($0.weightKg, $0.reps) }
            )
            results.append(prog)

            if !done.isEmpty {
                details.append(CompletedExerciseDetail(
                    id: UUID().uuidString,
                    exerciseName: item.exercise.name,
                    sets: done.map { CompletedSetRecord(weightKg: $0.weightKg, reps: $0.reps) },
                    volumeKg: exVol,
                    isNewPr: prog.isNewPr
                ))
            }

            if let idx = snapshot.exercises.firstIndex(where: { $0.id == item.exercise.id }) {
                snapshot.exercises[idx].prWeightKg = prog.newPrKg
                snapshot.exercises[idx].prDeltaKg = prog.prDeltaKg
                snapshot.exercises[idx].currentWorkingWeightKg = prog.newWorkingWeightKg
                snapshot.exercises[idx].stallCount = prog.newStallCount

                if prog.isNewPr {
                    let bestReps = done.max(by: { $0.weightKg < $1.weightKg })?.reps ?? 1
                    snapshot.prHistory.append(PrEntry(
                        id: nextId(), exerciseId: item.exercise.id, weightKg: prog.newPrKg, reps: bestReps,
                        estimated1RmKg: AdaptiveEngine.calculateEpley1RM(weightKg: prog.newPrKg, reps: bestReps),
                        recordedAtEpochMs: nowMs
                    ))
                }
            }
        }

        snapshot.sessions.insert(WorkoutSession(
            id: nextId(),
            splitTitle: splitTitle,
            splitIndex: splitIndex,
            startedAtEpochMs: nowMs - Int64(durationSec) * 1000,
            durationSec: max(1, durationSec),
            totalVolumeKg: totalVol,
            epochDay: today,
            details: details
        ), at: 0)

        if let dayIndex, let idx = snapshot.weeklyPlan.firstIndex(where: { $0.id == dayIndex }) {
            snapshot.weeklyPlan[idx].completedEpochDay = today
        }

        if var p = snapshot.profile {
            let count = AdaptiveEngine.splitSlotCount(for: p.splitType)
            p.nextSplitIndex = (splitIndex + 1) % count
            snapshot.profile = p
        }

        if !snapshot.visitedEpochDays.contains(today) {
            snapshot.visitedEpochDays.append(today)
        }
        snapshot.pausedWorkout = nil

        let bonus = snapshot.profile.map {
            AdaptiveEngine.calculateEffectiveTargets(profile: $0, workedOutOnDate: true, workoutVolumeKg: totalVol).bonusCalories
        } ?? 0

        persist()
        return WorkoutSummary(
            splitTitle: splitTitle,
            durationSec: durationSec,
            totalVolumeKg: totalVol,
            completedSets: completedSets,
            progressions: results,
            calorieBonusGranted: bonus
        )
    }

    // MARK: - Meals, Favorites & Recents (Zero hardcoded presets)

    func saveMeal(_ meal: MealEntry, saveAsFavorite: Bool = false) {
        if meal.id > 0, let idx = snapshot.meals.firstIndex(where: { $0.id == meal.id }) {
            snapshot.meals[idx] = meal
        } else {
            var created = meal
            created.id = nextId()
            snapshot.meals.append(created)
        }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let norm = meal.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !norm.isEmpty {
            let template = SavedMealTemplate(
                id: UUID().uuidString,
                mealType: meal.mealType,
                title: meal.title.trimmingCharacters(in: .whitespacesAndNewlines),
                calories: meal.calories,
                proteinG: meal.proteinG,
                fatG: meal.fatG,
                carbsG: meal.carbsG,
                lastUsedAtMs: nowMs
            )
            snapshot.recentMeals.removeAll { $0.title.lowercased() == norm }
            snapshot.recentMeals.insert(template, at: 0)
            if snapshot.recentMeals.count > 12 {
                snapshot.recentMeals = Array(snapshot.recentMeals.prefix(12))
            }

            if saveAsFavorite {
                snapshot.favoriteMeals.removeAll { $0.title.lowercased() == norm }
                snapshot.favoriteMeals.insert(template, at: 0)
            }
        }
        persist()
    }

    func toggleFavoriteMeal(_ template: SavedMealTemplate) {
        let norm = template.title.lowercased()
        if snapshot.favoriteMeals.contains(where: { $0.title.lowercased() == norm }) {
            snapshot.favoriteMeals.removeAll { $0.title.lowercased() == norm }
            toastMessage = "Удалено из любимых"
        } else {
            snapshot.favoriteMeals.insert(template, at: 0)
            toastMessage = "Сохранено в любимые ★"
        }
        persist()
    }

    func isFavoriteMeal(title: String) -> Bool {
        let norm = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return snapshot.favoriteMeals.contains { $0.title.lowercased() == norm }
    }

    func deleteFavoriteMeal(id: String) {
        snapshot.favoriteMeals.removeAll { $0.id == id }
        persist()
    }

    func deleteMeal(id: Int64) {
        snapshot.meals.removeAll { $0.id == id }
        persist()
    }

    // MARK: - Local Audio Library (Empty by default; multi-file import)

    func importAudioFiles(urls: [URL]) -> Int {
        var added = 0
        for url in urls {
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }

            let originalName = url.lastPathComponent
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            let fileSize = (attrs?[.size] as? Int64) ?? 0

            // Avoid duplicate imports of the same file
            if snapshot.tracks.contains(where: { $0.originalFileName == originalName && $0.fileSizeBytes == fileSize }) {
                continue
            }

            let ext = url.pathExtension.isEmpty ? "mp3" : url.pathExtension
            let destName = "\(UUID().uuidString).\(ext)"
            let destURL = audioDirectoryURL.appendingPathComponent(destName)
            do {
                try FileManager.default.copyItem(at: url, to: destURL)
                let (artist, title) = Self.parseTrackMetadata(from: url.deletingPathExtension().lastPathComponent)
                let trackId = UUID().uuidString
                let track = TrackItem(
                    id: trackId,
                    title: title,
                    artist: artist,
                    durationSec: 0,
                    colorIndex: snapshot.tracks.count % 5,
                    fileName: destName,
                    originalFileName: originalName,
                    fileSizeBytes: fileSize,
                    favorite: false,
                    addedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
                    lastPlayedAtMs: nil
                )
                snapshot.tracks.append(track)
                added += 1

                // Resolve duration asynchronously using iOS 17 async API
                Task { [weak self] in
                    let asset = AVURLAsset(url: destURL)
                    if let cmDuration = try? await asset.load(.duration) {
                        let secs = CMTimeGetSeconds(cmDuration)
                        if secs.isFinite && secs > 0 {
                            await MainActor.run {
                                if let idx = self?.snapshot.tracks.firstIndex(where: { $0.id == trackId }) {
                                    self?.snapshot.tracks[idx].durationSec = max(1, Int(secs.rounded()))
                                    self?.persist()
                                }
                            }
                        }
                    }
                }
            } catch {
                continue
            }
        }
        if added > 0 {
            persist()
            toastMessage = "Добавлено треков: \(added)"
        }
        return added
    }

    private static func parseTrackMetadata(from stem: String) -> (artist: String, title: String) {
        let cleaned = stem.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        for sep in [" - ", " — ", " – "] {
            let parts = cleaned.components(separatedBy: sep)
            if parts.count >= 2 {
                let artist = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let title = parts.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespacesAndNewlines)
                if !artist.isEmpty && !title.isEmpty {
                    return (artist, title)
                }
            }
        }
        return ("Локальный файл", cleaned.isEmpty ? "Без названия" : cleaned)
    }

    func toggleTrackFavorite(id: String) {
        guard let idx = snapshot.tracks.firstIndex(where: { $0.id == id }) else { return }
        snapshot.tracks[idx].favorite.toggle()
        persist()
    }

    func markTrackPlayed(id: String) {
        guard let idx = snapshot.tracks.firstIndex(where: { $0.id == id }) else { return }
        snapshot.tracks[idx].lastPlayedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
        persist()
    }

    func deleteTrack(_ track: TrackItem) {
        let file = audioDirectoryURL.appendingPathComponent(track.fileName)
        try? FileManager.default.removeItem(at: file)
        snapshot.tracks.removeAll { $0.id == track.id }
        persist()
    }

    func audioURL(for track: TrackItem) -> URL? {
        guard !track.fileName.isEmpty else { return nil }
        return audioDirectoryURL.appendingPathComponent(track.fileName)
    }

    // MARK: - Backup & Reset

    func exportBackupData() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(snapshot)
    }

    func importBackupData(_ data: Data) -> Bool {
        guard let decoded = try? JSONDecoder().decode(IronAppSnapshot.self, from: data) else {
            toastMessage = "Ошибка чтения файла бэкапа"
            return false
        }
        snapshot = decoded
        persist()
        toastMessage = "Данные восстановлены"
        return true
    }

    func resetAllData() {
        // Delete imported audio files & avatar
        if let files = try? FileManager.default.contentsOfDirectory(at: audioDirectoryURL, includingPropertiesForKeys: nil) {
            for file in files {
                try? FileManager.default.removeItem(at: file)
            }
        }
        try? FileManager.default.removeItem(at: avatarURL)
        avatarImage = nil
        snapshot = IronAppSnapshot()
        recordTodayVisited()
        persist()
    }

    // MARK: - WidgetKit Sync

    func syncWidgetSnapshot(
        currentTrackTitle: String? = nil,
        currentTrackArtist: String? = nil,
        isPlaying: Bool? = nil
    ) {
        if let currentTrackTitle { lastTrackTitle = currentTrackTitle }
        if let currentTrackArtist { lastTrackArtist = currentTrackArtist }
        if let isPlaying { lastIsPlaying = isPlaying }

        let today = IronFormatters.currentEpochDay()
        let todayMeals = snapshot.meals.filter { $0.epochDay == today }
        let eatenKcal = todayMeals.reduce(0) { $0 + $1.calories }
        let eatenProtein = todayMeals.reduce(0) { $0 + $1.proteinG }

        let todaySessions = snapshot.sessions.filter { $0.epochDay == today }
        let todayVol = todaySessions.reduce(0.0) { $0 + $1.totalVolumeKg }
        let eff = snapshot.profile.map {
            AdaptiveEngine.calculateEffectiveTargets(
                profile: $0,
                workedOutOnDate: !todaySessions.isEmpty,
                workoutVolumeKg: todayVol
            )
        }
        let targetKcal = eff?.totalCalories ?? 2400
        let targetProtein = eff?.proteinG ?? 150

        let weekly = AdaptiveEngine.computeWeeklyStats(
            sessions: snapshot.sessions,
            mealEpochDays: Set(snapshot.meals.map(\.epochDay)),
            profileCreatedEpochDay: snapshot.profile?.createdEpochDay ?? today,
            todayEpochDay: today
        )

        let planned = nextPlannedWorkout
        let best = snapshot.exercises.max { $0.prWeightKg < $1.prWeightKg }
        let bestStr = best.map { IronL10n.formatWeight($0.prWeightKg, unit: weightUnit, lang: lang) } ?? "0 \(weightUnit.symbol(lang: lang))"

        let displayVol = IronL10n.displayWeightValue(weekly.weeklyVolumeKg, unit: weightUnit)
        let volStr = IronFormatters.spacedInt(Int(displayVol.rounded()))

        let widgetSnap = WidgetSnapshot(
            updatedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            nextWorkoutTitle: snapshot.pausedWorkout?.splitTitle ?? planned.splitTitle,
            nextWorkoutDuration: planned.estimatedDurationLabel,
            nextWorkoutExerciseCount: planned.exercises.count,
            hasPausedWorkout: snapshot.pausedWorkout != nil,
            pausedCompletedSets: snapshot.pausedWorkout?.completedSets ?? 0,
            pausedTotalSets: snapshot.pausedWorkout?.totalSets ?? 0,
            caloriesEaten: eatenKcal,
            caloriesTarget: targetKcal,
            caloriesRemaining: max(0, targetKcal - eatenKcal),
            proteinEaten: eatenProtein,
            proteinTarget: targetProtein,
            workoutsThisWeek: weekly.workoutsThisWeek,
            streakDays: attendanceStreakDays,
            streakGoalDays: snapshot.streakGoalDays,
            weeklyVolumeDisplay: "\(volStr) \(weightUnit.symbol(lang: lang))",
            topExerciseName: best?.name ?? "—",
            topExerciseWeightDisplay: bestStr,
            currentTrackTitle: lastTrackTitle ?? (snapshot.tracks.first?.title ?? "Нет трека"),
            currentTrackArtist: lastTrackArtist ?? (snapshot.tracks.first?.artist ?? "IRON — PULSE"),
            isMusicPlaying: lastIsPlaying,
            weightUnitSymbol: weightUnit.symbol(lang: lang),
            accentLabel: "IRON — PULSE"
        )
        WidgetSnapshotStore.save(widgetSnap)
    }
}
