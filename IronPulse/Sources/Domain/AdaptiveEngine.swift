import Foundation

struct MacroTargets: Equatable {
    let calories: Int
    let proteinG: Int
    let fatG: Int
    let carbsG: Int
}

enum AdaptiveEngine {

    static func calculateBaseTargets(bodyWeightKg: Double, goal: FitnessGoal) -> MacroTargets {
        let safeWeight = min(160.0, max(45.0, bodyWeightKg))
        let maintenanceKcal = safeWeight * 32.0
        let calories = Int((maintenanceKcal * goal.caloriesFactor / 50.0).rounded()) * 50

        let proteinPerKg: Double = goal == .cut ? 2.2 : 2.0
        let fatPerKg: Double = switch goal {
        case .cut: 0.8
        case .bulk: 0.95
        case .maintain: 0.9
        }
        let proteinG = Int((safeWeight * proteinPerKg).rounded())
        let fatG = Int((safeWeight * fatPerKg).rounded())
        let remainingKcal = max(200, calories - proteinG * 4 - fatG * 9)
        let carbsG = Int((Double(remainingKcal) / 4.0).rounded())

        return MacroTargets(
            calories: calories,
            proteinG: proteinG,
            fatG: fatG,
            carbsG: carbsG
        )
    }

    static func calculateEffectiveTargets(
        profile: UserProfile,
        workedOutOnDate: Bool,
        workoutVolumeKg: Double
    ) -> EffectiveNutritionTargets {
        let base = profile.targetCalories
        guard profile.trainingDayBonusEnabled && workedOutOnDate else {
            return EffectiveNutritionTargets(
                baseCalories: base,
                bonusCalories: 0,
                totalCalories: base,
                proteinG: profile.targetProteinG,
                fatG: profile.targetFatG,
                carbsG: profile.targetCarbsG
            )
        }
        let scaledBonus: Int = if workoutVolumeKg >= 5000.0 {
            350
        } else if workoutVolumeKg >= 2500.0 {
            280
        } else {
            200
        }
        let bonusProtein = 10
        let bonusCarbs = max(35, Int((Double(scaledBonus - bonusProtein * 4) / 4.0).rounded()))
        return EffectiveNutritionTargets(
            baseCalories: base,
            bonusCalories: scaledBonus,
            totalCalories: base + scaledBonus,
            proteinG: profile.targetProteinG + bonusProtein,
            fatG: profile.targetFatG,
            carbsG: profile.targetCarbsG + bonusCarbs
        )
    }

    static func calculateEpley1RM(weightKg: Double, reps: Int) -> Double {
        guard weightKg > 0, reps > 0 else { return 0 }
        if reps == 1 { return weightKg }
        return roundToPlate(weightKg * (1.0 + Double(reps) / 30.0), step: 0.5)
    }

    static func roundToPlate(_ weightKg: Double, step: Double = 2.5) -> Double {
        guard weightKg > 0 else { return 0 }
        let safeStep = step > 0 ? step : 2.5
        return (weightKg / safeStep).rounded() * safeStep
    }

    static func evaluateProgression(
        exercise: Exercise,
        completedSets: [(weightKg: Double, reps: Int)]
    ) -> ProgressionResult {
        let validSets = completedSets.filter { $0.weightKg >= 0 && $0.reps > 0 }
        let maxHit = validSets.map(\.weightKg).max() ?? 0
        let isNewPr = maxHit > exercise.prWeightKg
        let newPrKg = isNewPr ? maxHit : exercise.prWeightKg
        let prDeltaKg = isNewPr ? (maxHit - exercise.prWeightKg) : exercise.prDeltaKg

        let step = exercise.category == .lower ? 5.0 : 2.5
        let prevWeight = exercise.currentWorkingWeightKg

        guard !validSets.isEmpty else {
            return ProgressionResult(
                exerciseId: exercise.id,
                exerciseName: exercise.name,
                previousWorkingWeightKg: prevWeight,
                newWorkingWeightKg: prevWeight,
                newStallCount: exercise.stallCount,
                previousPrKg: exercise.prWeightKg,
                newPrKg: newPrKg,
                prDeltaKg: prDeltaKg,
                isNewPr: isNewPr,
                reason: "Нет выполненных подходов — вес сохранён"
            )
        }

        let allTargetSetsHitTop = validSets.count >= exercise.targetSets &&
            validSets.allSatisfy { $0.weightKg >= prevWeight && $0.reps >= exercise.targetRepsMax }

        let avgReps = Double(validSets.map(\.reps).reduce(0, +)) / Double(validSets.count)
        let underperformed = validSets.count < max(1, (exercise.targetSets + 1) / 2) ||
            avgReps < Double(exercise.targetRepsMin)

        if allTargetSetsHitTop {
            let nextWeight = roundToPlate(prevWeight + step, step: 2.5)
            return ProgressionResult(
                exerciseId: exercise.id,
                exerciseName: exercise.name,
                previousWorkingWeightKg: prevWeight,
                newWorkingWeightKg: nextWeight,
                newStallCount: 0,
                previousPrKg: exercise.prWeightKg,
                newPrKg: newPrKg,
                prDeltaKg: prDeltaKg,
                isNewPr: isNewPr,
                reason: "Все подходы в цель — прогрессия +\(formatWeightShort(step)) кг"
            )
        }

        if underperformed {
            let nextStall = exercise.stallCount + 1
            if nextStall >= 2 && prevWeight > 20.0 {
                let deload = max(20.0, roundToPlate(prevWeight * 0.9, step: 2.5))
                return ProgressionResult(
                    exerciseId: exercise.id,
                    exerciseName: exercise.name,
                    previousWorkingWeightKg: prevWeight,
                    newWorkingWeightKg: deload,
                    newStallCount: 0,
                    previousPrKg: exercise.prWeightKg,
                    newPrKg: newPrKg,
                    prDeltaKg: prDeltaKg,
                    isNewPr: isNewPr,
                    reason: "2 недобора подряд — разгрузка −10%"
                )
            }
            return ProgressionResult(
                exerciseId: exercise.id,
                exerciseName: exercise.name,
                previousWorkingWeightKg: prevWeight,
                newWorkingWeightKg: prevWeight,
                newStallCount: nextStall,
                previousPrKg: exercise.prWeightKg,
                newPrKg: newPrKg,
                prDeltaKg: prDeltaKg,
                isNewPr: isNewPr,
                reason: "Закрепляем рабочий вес"
            )
        }

        return ProgressionResult(
            exerciseId: exercise.id,
            exerciseName: exercise.name,
            previousWorkingWeightKg: prevWeight,
            newWorkingWeightKg: prevWeight,
            newStallCount: 0,
            previousPrKg: exercise.prWeightKg,
            newPrKg: newPrKg,
            prDeltaKg: prDeltaKg,
            isNewPr: isNewPr,
            reason: "Хороший темп — держим вес"
        )
    }

    static func splitSlotCount(for splitType: SplitType) -> Int {
        switch splitType {
        case .ppl: 3
        case .upperLower, .fullBody: 2
        }
    }

    static func buildNextWorkout(profile: UserProfile, exercises: [Exercise]) -> PlannedWorkout {
        let ordered = exercises.sorted { $0.sortOrder < $1.sortOrder }
        let slotCount = splitSlotCount(for: profile.splitType)
        let idx = ((profile.nextSplitIndex % slotCount) + slotCount) % slotCount

        let (title, chosen): (String, [Exercise]) = switch profile.splitType {
        case .ppl:
            switch idx {
            case 0: ("День ног", ordered.filter { $0.splitTag == .legs })
            case 1: ("Грудь и плечи", ordered.filter { $0.splitTag == .push })
            default: ("Спина и руки", ordered.filter { $0.splitTag == .pull })
            }
        case .upperLower:
            switch idx {
            case 0: ("День ног", ordered.filter { $0.category == .lower })
            default: ("Верх тела", ordered.filter { $0.category == .upper })
            }
        case .fullBody:
            switch idx {
            case 0: ("Фуллбоди A", pickFullBody(ordered: ordered, variantA: true))
            default: ("Фуллбоди B", pickFullBody(ordered: ordered, variantA: false))
            }
        }

        let finalList = Array((chosen.isEmpty ? ordered : chosen).prefix(4))
        let totalSets = max(6, finalList.reduce(0) { $0 + $1.targetSets })
        let minMinutes = Int((Double(totalSets) * 3.5 / 5.0).rounded()) * 5
        return PlannedWorkout(
            splitTitle: title,
            splitIndex: idx,
            dayIndex: nil,
            estimatedDurationLabel: "\(minMinutes)–\(minMinutes + 15) мин",
            exercises: finalList
        )
    }

    static func defaultWorkoutSets(exercises: [Exercise]) -> [WorkoutSetTemplate] {
        let ordered = exercises.sorted { $0.sortOrder < $1.sortOrder }
        func mapItems(_ list: [Exercise]) -> [PlannedExerciseItem] {
            list.prefix(4).map {
                PlannedExerciseItem(
                    id: UUID().uuidString,
                    exerciseId: $0.id,
                    name: $0.name,
                    sets: $0.targetSets,
                    repsMin: $0.targetRepsMin,
                    repsMax: $0.targetRepsMax,
                    targetWeightKg: $0.currentWorkingWeightKg
                )
            }
        }
        return [
            WorkoutSetTemplate(
                id: "set-push",
                name: "Грудь и плечи",
                estimatedMinutes: 50,
                exercises: mapItems(ordered.filter { $0.splitTag == .push })
            ),
            WorkoutSetTemplate(
                id: "set-legs",
                name: "День ног",
                estimatedMinutes: 55,
                exercises: mapItems(ordered.filter { $0.splitTag == .legs })
            ),
            WorkoutSetTemplate(
                id: "set-pull",
                name: "Спина и руки",
                estimatedMinutes: 50,
                exercises: mapItems(ordered.filter { $0.splitTag == .pull })
            ),
        ]
    }

    static func defaultWeeklyPlan(exercises: [Exercise]) -> [WeeklyPlanDay] {
        let sets = defaultWorkoutSets(exercises: exercises)
        let push = sets.first(where: { $0.id == "set-push" })
        let legs = sets.first(where: { $0.id == "set-legs" })
        let pull = sets.first(where: { $0.id == "set-pull" })

        return [
            WeeklyPlanDay(id: 0, title: push?.name ?? "Грудь и плечи", isRestDay: false, estimatedMinutes: 50, exercises: push?.exercises ?? [], completedEpochDay: nil),
            WeeklyPlanDay(id: 1, title: "День отдыха", isRestDay: true, estimatedMinutes: 0, exercises: [], completedEpochDay: nil),
            WeeklyPlanDay(id: 2, title: legs?.name ?? "День ног", isRestDay: false, estimatedMinutes: 55, exercises: legs?.exercises ?? [], completedEpochDay: nil),
            WeeklyPlanDay(id: 3, title: "День отдыха", isRestDay: true, estimatedMinutes: 0, exercises: [], completedEpochDay: nil),
            WeeklyPlanDay(id: 4, title: pull?.name ?? "Спина и руки", isRestDay: false, estimatedMinutes: 50, exercises: pull?.exercises ?? [], completedEpochDay: nil),
            WeeklyPlanDay(id: 5, title: "День отдыха", isRestDay: true, estimatedMinutes: 0, exercises: [], completedEpochDay: nil),
            WeeklyPlanDay(id: 6, title: "День отдыха", isRestDay: true, estimatedMinutes: 0, exercises: [], completedEpochDay: nil),
        ]
    }

    static func buildWorkout(from day: WeeklyPlanDay, exercises: [Exercise]) -> PlannedWorkout {
        var resolved: [Exercise] = []
        var syntheticId: Int64 = -1
        for item in day.exercises {
            if let exId = item.exerciseId,
               let match = exercises.first(where: { $0.id == exId }) {
                var copy = match
                copy.targetSets = item.sets
                copy.targetRepsMin = item.repsMin
                copy.targetRepsMax = item.repsMax
                copy.currentWorkingWeightKg = item.targetWeightKg
                resolved.append(copy)
            } else if let byName = exercises.first(where: { $0.name.lowercased() == item.name.lowercased() }) {
                var copy = byName
                copy.targetSets = item.sets
                copy.targetRepsMin = item.repsMin
                copy.targetRepsMax = item.repsMax
                copy.currentWorkingWeightKg = item.targetWeightKg
                resolved.append(copy)
            } else {
                resolved.append(Exercise(
                    id: syntheticId,
                    name: item.name,
                    category: .upper,
                    splitTag: .push,
                    isCore: false,
                    prWeightKg: item.targetWeightKg,
                    prDeltaKg: 0,
                    currentWorkingWeightKg: item.targetWeightKg,
                    targetSets: item.sets,
                    targetRepsMin: item.repsMin,
                    targetRepsMax: item.repsMax,
                    stallCount: 0,
                    sortOrder: 999
                ))
                syntheticId -= 1
            }
        }
        let mins = max(20, day.estimatedMinutes)
        return PlannedWorkout(
            id: "day-\(day.id)-\(day.title)",
            splitTitle: day.title,
            splitIndex: day.id % 3,
            dayIndex: day.id,
            estimatedDurationLabel: "\(mins)–\(mins + 10) мин",
            exercises: resolved
        )
    }

    static func nextScheduledPlanDay(
        plan: [WeeklyPlanDay],
        todayWeekdayIndex: Int,
        todayEpochDay: Int
    ) -> WeeklyPlanDay? {
        guard !plan.isEmpty else { return nil }
        let byId = Dictionary(uniqueKeysWithValues: plan.map { ($0.id, $0) })
        for offset in 0..<7 {
            let idx = (todayWeekdayIndex + offset) % 7
            if let day = byId[idx], !day.isRestDay, !day.exercises.isEmpty {
                if offset == 0 && day.completedEpochDay == todayEpochDay {
                    continue
                }
                return day
            }
        }
        return nil
    }

    static func computeAttendanceStreak(
        visitedDays: Set<Int>,
        sessionDays: Set<Int>,
        todayEpochDay: Int
    ) -> Int {
        let active = visitedDays.union(sessionDays)
        var streak = 0
        var cursor: Int? = if active.contains(todayEpochDay) {
            todayEpochDay
        } else if active.contains(todayEpochDay - 1) {
            todayEpochDay - 1
        } else {
            nil
        }
        while let day = cursor, active.contains(day) {
            streak += 1
            cursor = day - 1
        }
        return streak
    }

    static func evaluateAwards(
        streakDays: Int,
        sessions: [WorkoutSession],
        exercises: [Exercise]
    ) -> [AwardStatus] {
        let totalVolume = sessions.reduce(0.0) { $0 + $1.totalVolumeKg }
        let hasPr = exercises.contains { $0.prDeltaKg > 0 } || sessions.contains { s in
            s.details.contains { $0.isNewPr }
        }
        let workoutsCount = sessions.count
        let volInt = Int(totalVolume.rounded())

        return [
            AwardStatus(
                id: "streak_7",
                symbol: "flame.fill",
                titleKey: "award_streak_7_t",
                descKey: "award_streak_7_d",
                unlocked: streakDays >= 7,
                progressText: "\(min(streakDays, 7))/7"
            ),
            AwardStatus(
                id: "streak_14",
                symbol: "bolt.fill",
                titleKey: "award_streak_14_t",
                descKey: "award_streak_14_d",
                unlocked: streakDays >= 14,
                progressText: "\(min(streakDays, 14))/14"
            ),
            AwardStatus(
                id: "streak_30",
                symbol: "crown.fill",
                titleKey: "award_streak_30_t",
                descKey: "award_streak_30_d",
                unlocked: streakDays >= 30,
                progressText: "\(min(streakDays, 30))/30"
            ),
            AwardStatus(
                id: "first_workout",
                symbol: "figure.strengthtraining.traditional",
                titleKey: "award_first_workout_t",
                descKey: "award_first_workout_d",
                unlocked: workoutsCount >= 1,
                progressText: "\(min(workoutsCount, 1))/1"
            ),
            AwardStatus(
                id: "first_pr",
                symbol: "trophy.fill",
                titleKey: "award_first_pr_t",
                descKey: "award_first_pr_d",
                unlocked: hasPr,
                progressText: hasPr ? "1/1" : "0/1"
            ),
            AwardStatus(
                id: "vol_10k",
                symbol: "scalemass.fill",
                titleKey: "award_vol_10k_t",
                descKey: "award_vol_10k_d",
                unlocked: volInt >= 10_000,
                progressText: "\(min(volInt, 10_000))/10 000"
            ),
        ]
    }

    private static func pickFullBody(ordered: [Exercise], variantA: Bool) -> [Exercise] {
        let legs = ordered.filter { $0.splitTag == .legs }
        let push = ordered.filter { $0.splitTag == .push }
        let pull = ordered.filter { $0.splitTag == .pull }
        let idx = variantA ? 0 : 1
        var seen = Set<Int64>()
        let candidates = [
            idx < legs.count ? legs[idx] : legs.first,
            idx < push.count ? push[idx] : push.first,
            idx < pull.count ? pull[idx] : pull.first,
            (variantA ? 1 : 2) < legs.count ? legs[variantA ? 1 : 2] : nil,
        ].compactMap { $0 }
        return candidates.filter { seen.insert($0.id).inserted }
    }

    static func computeWeeklyStats(
        sessions: [WorkoutSession],
        mealEpochDays: Set<Int>,
        profileCreatedEpochDay: Int,
        todayEpochDay: Int
    ) -> WeeklyActivityStats {
        let weekStart = todayEpochDay - 6
        let weekSessions = sessions.filter { $0.epochDay >= weekStart && $0.epochDay <= todayEpochDay }
        let workoutsThisWeek = weekSessions.count
        let weeklyVolumeKg = weekSessions.reduce(0.0) { $0 + $1.totalVolumeKg }

        let activeDays = Set(sessions.map(\.epochDay)).union(mealEpochDays)
        var streak = 0
        var cursor: Int? = if activeDays.contains(todayEpochDay) {
            todayEpochDay
        } else if activeDays.contains(todayEpochDay - 1) {
            todayEpochDay - 1
        } else {
            nil
        }
        while let day = cursor, activeDays.contains(day) {
            streak += 1
            cursor = day - 1
        }

        let programDay = max(1, todayEpochDay - profileCreatedEpochDay + 1)
        return WeeklyActivityStats(
            workoutsThisWeek: workoutsThisWeek,
            weeklyVolumeKg: weeklyVolumeKg,
            streakDays: streak,
            programDayNumber: programDay
        )
    }

    static func formatWeightShort(_ weightKg: Double) -> String {
        let rounded = (weightKg * 10.0).rounded() / 10.0
        return rounded.truncatingRemainder(dividingBy: 1.0) == 0
            ? String(Int(rounded))
            : String(rounded)
    }
}
