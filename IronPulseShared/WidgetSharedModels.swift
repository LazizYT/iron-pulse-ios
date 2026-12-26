import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

enum IronAppGroup {
    static let identifier = "group.com.iron.pulse"
}

struct WidgetSnapshot: Codable, Equatable {
    var updatedAtMs: Int64
    var nextWorkoutTitle: String
    var nextWorkoutDuration: String
    var nextWorkoutExerciseCount: Int
    var hasPausedWorkout: Bool
    var pausedCompletedSets: Int
    var pausedTotalSets: Int

    var caloriesEaten: Int
    var caloriesTarget: Int
    var caloriesRemaining: Int
    var proteinEaten: Int
    var proteinTarget: Int

    var workoutsThisWeek: Int
    var streakDays: Int
    var streakGoalDays: Int
    var weeklyVolumeDisplay: String

    var topExerciseName: String
    var topExerciseWeightDisplay: String

    var currentTrackTitle: String
    var currentTrackArtist: String
    var isMusicPlaying: Bool

    var weightUnitSymbol: String
    var accentLabel: String

    static let placeholder = WidgetSnapshot(
        updatedAtMs: 0,
        nextWorkoutTitle: "Грудь и плечи",
        nextWorkoutDuration: "45–60 мин",
        nextWorkoutExerciseCount: 4,
        hasPausedWorkout: false,
        pausedCompletedSets: 0,
        pausedTotalSets: 0,
        caloriesEaten: 0,
        caloriesTarget: 2400,
        caloriesRemaining: 2400,
        proteinEaten: 0,
        proteinTarget: 150,
        workoutsThisWeek: 0,
        streakDays: 0,
        streakGoalDays: 7,
        weeklyVolumeDisplay: "0",
        topExerciseName: "—",
        topExerciseWeightDisplay: "0 кг",
        currentTrackTitle: "Нет трека",
        currentTrackArtist: "IRON — PULSE",
        isMusicPlaying: false,
        weightUnitSymbol: "кг",
        accentLabel: "IRON — PULSE"
    )
}

enum WidgetSnapshotStore {
    private static let fileName = "widget_snapshot.json"

    private static var containerURL: URL {
        if let shared = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: IronAppGroup.identifier) {
            return shared
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }

    private static var fileURL: URL {
        containerURL.appendingPathComponent(fileName)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    static func load() -> WidgetSnapshot {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return .placeholder
        }
        return decoded
    }
}
