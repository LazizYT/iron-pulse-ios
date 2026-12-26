import Foundation
#if canImport(ActivityKit)
import ActivityKit

struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var currentExerciseName: String
        var completedSets: Int
        var totalSets: Int
        var restEndDate: Date?
        var totalVolumeKg: Double
        var weightUnit: String
        var isPaused: Bool
    }

    let splitTitle: String
    let startedAt: Date
}
#endif
