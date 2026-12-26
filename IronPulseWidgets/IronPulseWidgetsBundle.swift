import ActivityKit
import SwiftUI
import WidgetKit

private enum WidgetTheme {
    static let bg = Color(red: 0x0D / 255.0, green: 0x0F / 255.0, blue: 0x13 / 255.0)
    static let surface = Color(red: 0x17 / 255.0, green: 0x1A / 255.0, blue: 0x21 / 255.0)
    static let lime = Color(red: 0xC7 / 255.0, green: 0xE8 / 255.0, blue: 0x2D / 255.0)
    static let amber = Color(red: 0xE5 / 255.0, green: 0xA0 / 255.0, blue: 0x32 / 255.0)
    static let muted = Color(red: 0x8B / 255.0, green: 0x93 / 255.0, blue: 0xA0 / 255.0)
}

struct IronTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct IronWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> IronTimelineEntry {
        IronTimelineEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (IronTimelineEntry) -> Void) {
        completion(IronTimelineEntry(date: Date(), snapshot: WidgetSnapshotStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<IronTimelineEntry>) -> Void) {
        let entry = IronTimelineEntry(date: Date(), snapshot: WidgetSnapshotStore.load())
        let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

// MARK: - 1. Next Workout Widget (Small)

struct NextWorkoutWidget: Widget {
    let kind: String = "NextWorkoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IronWidgetProvider()) { entry in
            NextWorkoutWidgetView(snap: entry.snapshot)
                .containerBackground(WidgetTheme.bg, for: .widget)
                .widgetURL(URL(string: "ironpulse://start-workout"))
        }
        .configurationDisplayName("Следующая тренировка")
        .description("Быстрый запуск или продолжение тренировки.")
        .supportedFamilies([.systemSmall])
    }
}

private struct NextWorkoutWidgetView: View {
    let snap: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("PULSE")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(WidgetTheme.lime)
                Spacer()
                if snap.hasPausedWorkout {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(WidgetTheme.amber)
                } else {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(WidgetTheme.lime)
                }
            }

            Spacer(minLength: 0)

            Text(snap.hasPausedWorkout ? "ПАУЗА" : "ДАЛЕЕ")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(snap.hasPausedWorkout ? WidgetTheme.amber : WidgetTheme.muted)

            Text(snap.nextWorkoutTitle)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(2)

            if snap.hasPausedWorkout {
                Text("\(snap.pausedCompletedSets)/\(snap.pausedTotalSets) подх.")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WidgetTheme.amber)
            } else {
                Text("\(snap.nextWorkoutExerciseCount) упр. · \(snap.nextWorkoutDuration)")
                    .font(.system(size: 11))
                    .foregroundStyle(WidgetTheme.muted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 2. Calories Ring Widget (Small)

struct CaloriesWidget: Widget {
    let kind: String = "CaloriesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IronWidgetProvider()) { entry in
            CaloriesWidgetView(snap: entry.snapshot)
                .containerBackground(WidgetTheme.bg, for: .widget)
                .widgetURL(URL(string: "ironpulse://nutrition"))
        }
        .configurationDisplayName("Калории и БЖУ")
        .description("Остаток калорий и прогресс по белку за день.")
        .supportedFamilies([.systemSmall])
    }
}

private struct CaloriesWidgetView: View {
    let snap: WidgetSnapshot

    private var progress: Double {
        guard snap.caloriesTarget > 0 else { return 0 }
        return min(1.0, max(0, Double(snap.caloriesEaten) / Double(snap.caloriesTarget)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("ПИТАНИЕ")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(WidgetTheme.muted)
                Spacer()
                Text("Б \(snap.proteinEaten)/\(snap.proteinTarget)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(WidgetTheme.lime)
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(WidgetTheme.surface, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(WidgetTheme.lime, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.white)
                }
                .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(snap.caloriesRemaining)")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(.white)
                    Text("ккал\nосталось")
                        .font(.system(size: 10))
                        .foregroundStyle(WidgetTheme.muted)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 3. Activity & Records Widget (Medium)

struct ActivityRecordsWidget: Widget {
    let kind: String = "ActivityRecordsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IronWidgetProvider()) { entry in
            ActivityRecordsWidgetView(snap: entry.snapshot)
                .containerBackground(WidgetTheme.bg, for: .widget)
                .widgetURL(URL(string: "ironpulse://records"))
        }
        .configurationDisplayName("Активность и рекорды")
        .description("Тренировки за неделю, серия посещений и лучший рекорд.")
        .supportedFamilies([.systemMedium])
    }
}

private struct ActivityRecordsWidgetView: View {
    let snap: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("IRON — PULSE")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(WidgetTheme.lime)
                Spacer()
                Text("СЕРИЯ \(snap.streakDays)/\(snap.streakGoalDays) ДН.")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(WidgetTheme.amber)
            }

            HStack(spacing: 12) {
                metricBox(value: "\(snap.workoutsThisWeek)", label: "тренировок", accent: WidgetTheme.lime)
                metricBox(value: snap.weeklyVolumeDisplay, label: "объём недели", accent: .white)
            }

            HStack {
                Text("ЛУЧШИЙ PR: \(snap.topExerciseName.uppercased())")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(WidgetTheme.muted)
                    .lineLimit(1)
                Spacer()
                Text(snap.topExerciseWeightDisplay)
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(WidgetTheme.lime)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func metricBox(value: String, label: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(WidgetTheme.muted)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WidgetTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - 4. Music Now Playing Widget (Medium)

struct MusicNowPlayingWidget: Widget {
    let kind: String = "MusicNowPlayingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IronWidgetProvider()) { entry in
            MusicNowPlayingWidgetView(snap: entry.snapshot)
                .containerBackground(WidgetTheme.bg, for: .widget)
                .widgetURL(URL(string: "ironpulse://music"))
        }
        .configurationDisplayName("Музыка IRON")
        .description("Текущий локальный трек и быстрый переход в плеер.")
        .supportedFamilies([.systemMedium])
    }
}

private struct MusicNowPlayingWidgetView: View {
    let snap: WidgetSnapshot

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(WidgetTheme.lime)
                .frame(width: 68, height: 68)
                .overlay(
                    Image(systemName: snap.isMusicPlaying ? "waveform" : "music.note")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(WidgetTheme.bg)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(snap.isMusicPlaying ? "СЕЙЧАС ИГРАЕТ" : "ЛОКАЛЬНАЯ МУЗЫКА")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(snap.isMusicPlaying ? WidgetTheme.lime : WidgetTheme.muted)
                Text(snap.currentTrackTitle)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(snap.currentTrackArtist)
                    .font(.system(size: 13))
                    .foregroundStyle(WidgetTheme.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Image(systemName: snap.isMusicPlaying ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: 32))
                .foregroundStyle(WidgetTheme.lime)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 5. Live Activity & Dynamic Island

struct WorkoutLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            // Lock Screen / Notification Banner
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(context.attributes.splitTitle, systemImage: "flame.fill")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(WidgetTheme.lime)
                    Spacer()
                    Text("\(context.state.completedSets)/\(context.state.totalSets) подх.")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.isPaused ? "НА ПАУЗЕ" : "ТЕКУЩЕЕ УПРАЖНЕНИЕ")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(context.state.isPaused ? WidgetTheme.amber : WidgetTheme.muted)
                        Text(context.state.currentExerciseName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }

                    Spacer()

                    if let restEnd = context.state.restEndDate, restEnd > Date() {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("ОТДЫХ")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(WidgetTheme.lime)
                            Text(timerInterval: Date()...restEnd, countsDown: true)
                                .font(.system(size: 20, weight: .heavy))
                                .monospacedDigit()
                                .foregroundStyle(WidgetTheme.lime)
                        }
                    } else {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("ОБЪЁМ")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(WidgetTheme.muted)
                            Text("\(Int(context.state.totalVolumeKg.rounded())) \(context.state.weightUnit)")
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                    }
                }

                let pct = min(1.0, Double(context.state.completedSets) / Double(max(1, context.state.totalSets)))
                ProgressView(value: pct)
                    .tint(WidgetTheme.lime)
            }
            .padding(14)
            .activityBackgroundTint(WidgetTheme.bg)
            .activitySystemActionForegroundColor(WidgetTheme.lime)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(context.state.completedSets)/\(context.state.totalSets)", systemImage: "flame.fill")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(WidgetTheme.lime)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let restEnd = context.state.restEndDate, restEnd > Date() {
                        Text(timerInterval: Date()...restEnd, countsDown: true)
                            .font(.system(size: 16, weight: .heavy))
                            .monospacedDigit()
                            .foregroundStyle(WidgetTheme.lime)
                    } else {
                        Text("\(Int(context.state.totalVolumeKg.rounded())) \(context.state.weightUnit)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.state.currentExerciseName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        ProgressView(value: min(1.0, Double(context.state.completedSets) / Double(max(1, context.state.totalSets))))
                            .tint(WidgetTheme.lime)
                    }
                }
            } compactLeading: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(WidgetTheme.lime)
            } compactTrailing: {
                if let restEnd = context.state.restEndDate, restEnd > Date() {
                    Text(timerInterval: Date()...restEnd, countsDown: true)
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(WidgetTheme.lime)
                        .frame(maxWidth: 44)
                } else {
                    Text("\(context.state.completedSets)/\(context.state.totalSets)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }
            } minimal: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(WidgetTheme.lime)
            }
            .widgetURL(URL(string: "ironpulse://start-workout"))
        }
    }
}

@main
struct IronPulseWidgetsBundle: WidgetBundle {
    var body: some Widget {
        NextWorkoutWidget()
        CaloriesWidget()
        ActivityRecordsWidget()
        MusicNowPlayingWidget()
        WorkoutLiveActivityWidget()
    }
}
