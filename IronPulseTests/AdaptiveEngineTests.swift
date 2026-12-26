import XCTest
@testable import IronPulse

final class AdaptiveEngineTests: XCTestCase {

    func testCalculateBaseTargetsRespectsGoalOrder() {
        let cut = AdaptiveEngine.calculateBaseTargets(bodyWeightKg: 80, goal: .cut)
        let maintain = AdaptiveEngine.calculateBaseTargets(bodyWeightKg: 80, goal: .maintain)
        let bulk = AdaptiveEngine.calculateBaseTargets(bodyWeightKg: 80, goal: .bulk)

        XCTAssertLessThan(cut.calories, maintain.calories)
        XCTAssertLessThan(maintain.calories, bulk.calories)
        XCTAssertGreaterThanOrEqual(cut.proteinG, maintain.proteinG)
        XCTAssertGreaterThan(bulk.carbsG, cut.carbsG)
    }

    func testCalculateEffectiveTargetsAddsBonusOnTrainingDays() {
        var profile = UserProfile(
            name: "Алекс", bodyWeightKg: 80, goal: .bulk, splitType: .ppl,
            createdEpochDay: 100, nextSplitIndex: 0,
            targetCalories: 2400, targetProteinG: 150, targetFatG: 70, targetCarbsG: 250,
            trainingDayBonusEnabled: true, onboardingCompleted: true
        )

        let rest = AdaptiveEngine.calculateEffectiveTargets(profile: profile, workedOutOnDate: false, workoutVolumeKg: 0)
        XCTAssertEqual(rest.bonusCalories, 0)
        XCTAssertEqual(rest.totalCalories, 2400)

        let heavy = AdaptiveEngine.calculateEffectiveTargets(profile: profile, workedOutOnDate: true, workoutVolumeKg: 5500)
        XCTAssertEqual(heavy.bonusCalories, 350)
        XCTAssertEqual(heavy.totalCalories, 2750)
        XCTAssertEqual(heavy.proteinG, 160)

        profile.trainingDayBonusEnabled = false
        let disabled = AdaptiveEngine.calculateEffectiveTargets(profile: profile, workedOutOnDate: true, workoutVolumeKg: 5500)
        XCTAssertEqual(disabled.bonusCalories, 0)
    }

    func testEvaluateProgressionHandlesIncreasePrAndDeload() {
        let bench = Exercise(
            id: 1, name: "Жим лёжа", category: .upper, splitTag: .push, isCore: true,
            prWeightKg: 100, prDeltaKg: 0, currentWorkingWeightKg: 85,
            targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: 1
        )
        let prog = AdaptiveEngine.evaluateProgression(
            exercise: bench,
            completedSets: [(85, 8), (85, 8), (85, 8)]
        )
        XCTAssertEqual(prog.newWorkingWeightKg, 87.5, accuracy: 0.01)
        XCTAssertEqual(prog.newStallCount, 0)
        XCTAssertFalse(prog.isNewPr)

        let firstStall = AdaptiveEngine.evaluateProgression(
            exercise: bench,
            completedSets: [(85, 4), (85, 4), (85, 3)]
        )
        XCTAssertEqual(firstStall.newStallCount, 1)

        var stalled = bench
        stalled.stallCount = firstStall.newStallCount
        let deload = AdaptiveEngine.evaluateProgression(
            exercise: stalled,
            completedSets: [(85, 4), (85, 4), (85, 3)]
        )
        XCTAssertEqual(deload.newWorkingWeightKg, 77.5, accuracy: 0.01)
        XCTAssertEqual(deload.newStallCount, 0)
    }

    func testBuildNextWorkoutRotatesSplit() {
        var profile = UserProfile(
            name: "Алекс", bodyWeightKg: 80, goal: .bulk, splitType: .ppl,
            createdEpochDay: 100, nextSplitIndex: 0,
            targetCalories: 2400, targetProteinG: 150, targetFatG: 70, targetCarbsG: 250,
            trainingDayBonusEnabled: true, onboardingCompleted: true
        )
        let exercises = [
            Exercise(id: 1, name: "Приседания", category: .lower, splitTag: .legs, isCore: true, prWeightKg: 120, prDeltaKg: 0, currentWorkingWeightKg: 100, targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: 1),
            Exercise(id: 2, name: "Жим лёжа", category: .upper, splitTag: .push, isCore: true, prWeightKg: 100, prDeltaKg: 0, currentWorkingWeightKg: 85, targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: 2),
            Exercise(id: 3, name: "Становая тяга", category: .lower, splitTag: .pull, isCore: true, prWeightKg: 160, prDeltaKg: 0, currentWorkingWeightKg: 140, targetSets: 3, targetRepsMin: 5, targetRepsMax: 6, stallCount: 0, sortOrder: 3),
        ]

        XCTAssertEqual(AdaptiveEngine.buildNextWorkout(profile: profile, exercises: exercises).splitTitle, "День ног")
        profile.nextSplitIndex = 1
        XCTAssertEqual(AdaptiveEngine.buildNextWorkout(profile: profile, exercises: exercises).splitTitle, "Грудь и плечи")
        profile.nextSplitIndex = 2
        XCTAssertEqual(AdaptiveEngine.buildNextWorkout(profile: profile, exercises: exercises).splitTitle, "Спина и руки")
    }

    func testBuildWorkoutFromWeeklyPlanDay() {
        let bench = Exercise(id: 10, name: "Жим лёжа", category: .upper, splitTag: .push, isCore: true, prWeightKg: 100, prDeltaKg: 0, currentWorkingWeightKg: 85, targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: 1)
        let day = WeeklyPlanDay(
            id: 0,
            title: "Грудь",
            isRestDay: false,
            estimatedMinutes: 45,
            exercises: [
                PlannedExerciseItem(id: "i1", exerciseId: 10, name: "Жим лёжа", sets: 4, repsMin: 8, repsMax: 10, targetWeightKg: 80),
                PlannedExerciseItem(id: "i2", exerciseId: nil, name: "Разводка", sets: 3, repsMin: 12, repsMax: 15, targetWeightKg: 14),
            ],
            completedEpochDay: nil
        )
        let planned = AdaptiveEngine.buildWorkout(from: day, exercises: [bench])
        XCTAssertEqual(planned.splitTitle, "Грудь")
        XCTAssertEqual(planned.dayIndex, 0)
        XCTAssertEqual(planned.exercises.count, 2)
        XCTAssertEqual(planned.exercises[0].targetSets, 4)
        XCTAssertEqual(planned.exercises[1].name, "Разводка")
    }

    func testAttendanceStreakAndAwardsUnlock() {
        let today = 20_000
        let visited: Set<Int> = Set((0...6).map { today - $0 })
        let streak = AdaptiveEngine.computeAttendanceStreak(visitedDays: visited, sessionDays: [], todayEpochDay: today)
        XCTAssertEqual(streak, 7)

        let session = WorkoutSession(
            id: 1, splitTitle: "Ноги", splitIndex: 0,
            startedAtEpochMs: 1000, durationSec: 3000, totalVolumeKg: 10_500, epochDay: today,
            details: [CompletedExerciseDetail(id: "d1", exerciseName: "Приседания", sets: [CompletedSetRecord(weightKg: 120, reps: 5)], volumeKg: 600, isNewPr: true)]
        )
        let awards = AdaptiveEngine.evaluateAwards(streakDays: streak, sessions: [session], exercises: [])
        XCTAssertTrue(awards.first(where: { $0.id == "streak_7" })?.unlocked == true)
        XCTAssertFalse(awards.first(where: { $0.id == "streak_14" })?.unlocked == true)
        XCTAssertTrue(awards.first(where: { $0.id == "first_workout" })?.unlocked == true)
        XCTAssertTrue(awards.first(where: { $0.id == "first_pr" })?.unlocked == true)
        XCTAssertTrue(awards.first(where: { $0.id == "vol_10k" })?.unlocked == true)
    }

    func testWeightAndHeightUnitConversions() {
        let lb = IronL10n.displayWeightValue(100, unit: .lb)
        XCTAssertEqual(lb, 220.5, accuracy: 0.2)
        let backKg = IronL10n.kgFromDisplay(lb, unit: .lb)
        XCTAssertEqual(backKg, 100.0, accuracy: 0.2)
        XCTAssertEqual(IronL10n.formatHeight(180, unit: .ft, lang: .en), "5'11\"")
        XCTAssertEqual(IronL10n.formatHeight(180, unit: .cm, lang: .ru), "180 см")
    }

    func testPausedWorkoutSnapshotRoundTrip() throws {
        let ex = Exercise(id: 5, name: "Жим лёжа", category: .upper, splitTag: .push, isCore: true, prWeightKg: 100, prDeltaKg: 0, currentWorkingWeightKg: 85, targetSets: 3, targetRepsMin: 6, targetRepsMax: 8, stallCount: 0, sortOrder: 1)
        let draft = PausedWorkoutDraft(
            splitTitle: "Грудь и плечи",
            splitIndex: 1,
            dayIndex: 0,
            startedAtMs: 123_456,
            pausedAtMs: 124_000,
            elapsedSec: 544,
            exercises: [
                ActiveWorkoutExercise(exercise: ex, sets: [
                    ActiveSetState(setNumber: 1, weightKg: 85, reps: 8, completed: true),
                    ActiveSetState(setNumber: 2, weightKg: 85, reps: 8, completed: false),
                ])
            ]
        )
        let snap = IronAppSnapshot(pausedWorkout: draft)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(IronAppSnapshot.self, from: data)
        XCTAssertEqual(decoded.version, 3)
        XCTAssertEqual(decoded.pausedWorkout?.completedSets, 1)
        XCTAssertEqual(decoded.pausedWorkout?.totalSets, 2)
        XCTAssertEqual(decoded.pausedWorkout?.splitTitle, "Грудь и плечи")
        XCTAssertTrue(decoded.tracks.isEmpty)
        XCTAssertTrue(decoded.meals.isEmpty)
    }
}
