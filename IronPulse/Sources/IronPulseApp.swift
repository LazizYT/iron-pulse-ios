import SwiftUI

@main
struct IronPulseApp: App {
    @State private var store = IronStore()
    @State private var audioManager = WorkoutAudioManager()
    @State private var liveActivity = LiveActivityManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(store: store, audioManager: audioManager, liveActivity: liveActivity)
                .preferredColorScheme(store.preferredColorScheme)
                .onAppear {
                    audioManager.configure(
                        urlResolver: { track in
                            store.audioURL(for: track)
                        },
                        onTrackStarted: { track in
                            store.markTrackPlayed(id: track.id)
                        },
                        onPlaybackStateChange: { track, playing in
                            store.syncWidgetSnapshot(
                                currentTrackTitle: track?.title,
                                currentTrackArtist: track?.artist,
                                isPlaying: playing
                            )
                        }
                    )
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        store.recordTodayVisited()
                        store.syncWidgetSnapshot()
                    }
                }
        }
    }
}

struct RootView: View {
    @Bindable var store: IronStore
    let audioManager: WorkoutAudioManager
    let liveActivity: LiveActivityManager

    @State private var selectedTab: MainTab = .overview
    @State private var showSettings = false
    @State private var launchTarget: WorkoutLaunchTarget?
    @State private var lastWorkoutSummary: WorkoutSummary?

    private var showFloatingMiniPlayer: Bool {
        audioManager.currentTrack != nil &&
            !audioManager.isMiniPlayerDismissed &&
            selectedTab != .music
    }

    var body: some View {
        ZStack {
            if let profile = store.snapshot.profile, profile.onboardingCompleted {
                ZStack(alignment: .bottom) {
                    TabView(selection: $selectedTab) {
                        OverviewView(
                            store: store,
                            profile: profile,
                            onOpenSettings: { showSettings = true },
                            onOpenPlan: { selectedTab = .plan },
                            onViewAllRecords: { selectedTab = .records },
                            onStartWorkout: { planned in launchTarget = .fresh(planned) },
                            onResumeWorkout: { draft in launchTarget = .resume(draft) }
                        )
                        .tabItem {
                            Label(IronL10n.t("tab_overview", store.lang), systemImage: "house.fill")
                        }
                        .tag(MainTab.overview)

                        PlanView(
                            store: store,
                            onOpenSettings: { showSettings = true },
                            onStartWorkout: { planned in launchTarget = .fresh(planned) },
                            onResumeWorkout: { draft in launchTarget = .resume(draft) }
                        )
                        .tabItem {
                            Label(IronL10n.t("tab_plan", store.lang), systemImage: "calendar")
                        }
                        .tag(MainTab.plan)

                        RecordsView(
                            store: store,
                            onOpenSettings: { showSettings = true }
                        )
                        .tabItem {
                            Label(IronL10n.t("tab_records", store.lang), systemImage: "arrow.up.right")
                        }
                        .tag(MainTab.records)

                        NutritionView(
                            store: store,
                            profile: profile,
                            onOpenSettings: { showSettings = true }
                        )
                        .tabItem {
                            Label(IronL10n.t("tab_nutrition", store.lang), systemImage: "record.circle")
                        }
                        .tag(MainTab.nutrition)

                        MusicView(
                            store: store,
                            audioManager: audioManager,
                            onOpenSettings: { showSettings = true }
                        )
                        .tabItem {
                            Label(IronL10n.t("tab_music", store.lang), systemImage: "music.note.list")
                        }
                        .tag(MainTab.music)
                    }
                    .tint(IronColors.lime)

                    if showFloatingMiniPlayer {
                        MiniPlayerBarView(
                            audioManager: audioManager,
                            tracks: store.snapshot.tracks,
                            onOpenMusic: { selectedTab = .music }
                        )
                        .padding(.horizontal, 12)
                        .padding(.bottom, 58)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.85), value: showFloatingMiniPlayer)
                .sheet(isPresented: $showSettings) {
                    SettingsView(store: store, profile: profile)
                }
                .fullScreenCover(item: $launchTarget) { target in
                    ActiveWorkoutView(
                        store: store,
                        audioManager: audioManager,
                        liveActivity: liveActivity,
                        launchTarget: target,
                        onFinish: { splitTitle, splitIndex, dayIndex, durationSec, exercises in
                            liveActivity.end()
                            let summary = store.finishWorkout(
                                splitTitle: splitTitle,
                                splitIndex: splitIndex,
                                dayIndex: dayIndex,
                                durationSec: durationSec,
                                activeExercises: exercises
                            )
                            launchTarget = nil
                            lastWorkoutSummary = summary
                        },
                        onPauseAndExit: { draft in
                            store.savePausedWorkout(draft)
                            launchTarget = nil
                        },
                        onDiscard: {
                            liveActivity.end()
                            store.discardPausedWorkout()
                            launchTarget = nil
                        }
                    )
                }
                .sheet(item: $lastWorkoutSummary) { summary in
                    WorkoutSummarySheet(summary: summary, store: store) {
                        lastWorkoutSummary = nil
                    }
                }
                .onOpenURL { url in
                    handleWidgetDeepLink(url)
                }
            } else {
                OnboardingView(store: store)
            }

            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(IronColors.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(IronColors.surfaceElevated, in: Capsule())
                        .overlay(Capsule().strokeBorder(IronColors.lime.opacity(0.45), lineWidth: 1))
                        .padding(.bottom, showFloatingMiniPlayer ? 124 : 76)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
                .task(id: toast) {
                    try? await Task.sleep(for: .seconds(2.2))
                    if store.toastMessage == toast {
                        store.toastMessage = nil
                    }
                }
            }
        }
    }

    private func handleWidgetDeepLink(_ url: URL) {
        guard url.scheme == "ironpulse" else { return }
        switch url.host {
        case "start-workout":
            if let draft = store.snapshot.pausedWorkout {
                launchTarget = .resume(draft)
            } else {
                let planned = store.nextPlannedWorkout
                if !planned.exercises.isEmpty {
                    launchTarget = .fresh(planned)
                } else {
                    selectedTab = .plan
                }
            }
        case "plan": selectedTab = .plan
        case "records": selectedTab = .records
        case "nutrition": selectedTab = .nutrition
        case "music": selectedTab = .music
        default: selectedTab = .overview
        }
    }
}
