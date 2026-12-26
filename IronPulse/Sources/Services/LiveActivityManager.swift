import Foundation
import Observation
#if canImport(ActivityKit)
import ActivityKit
#endif

@Observable
final class LiveActivityManager {
    #if canImport(ActivityKit)
    private var currentActivity: Activity<WorkoutActivityAttributes>?
    #endif

    func start(
        splitTitle: String,
        currentExerciseName: String,
        completedSets: Int,
        totalSets: Int,
        weightUnit: String
    ) {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end()
        let attrs = WorkoutActivityAttributes(splitTitle: splitTitle, startedAt: Date())
        let state = WorkoutActivityAttributes.ContentState(
            currentExerciseName: currentExerciseName,
            completedSets: completedSets,
            totalSets: max(1, totalSets),
            restEndDate: nil,
            totalVolumeKg: 0,
            weightUnit: weightUnit,
            isPaused: false
        )
        do {
            currentActivity = try Activity.request(
                attributes: attrs,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
        } catch {
            currentActivity = nil
        }
        #endif
    }

    func update(
        currentExerciseName: String,
        completedSets: Int,
        totalSets: Int,
        restEndDate: Date?,
        totalVolumeKg: Double,
        weightUnit: String,
        isPaused: Bool = false
    ) {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        let state = WorkoutActivityAttributes.ContentState(
            currentExerciseName: currentExerciseName,
            completedSets: completedSets,
            totalSets: max(1, totalSets),
            restEndDate: restEndDate,
            totalVolumeKg: totalVolumeKg,
            weightUnit: weightUnit,
            isPaused: isPaused
        )
        Task {
            await activity.update(.init(state: state, staleDate: nil))
        }
        #endif
    }

    func end() {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        currentActivity = nil
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }
}
