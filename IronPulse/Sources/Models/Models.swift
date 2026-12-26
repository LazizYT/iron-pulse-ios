import Foundation

enum FitnessGoal: String, Codable, CaseIterable, Identifiable {
    case bulk = "BULK"
    case cut = "CUT"
    case maintain = "MAINTAIN"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .bulk: "Набор массы"
        case .cut: "Похудение"
        case .maintain: "Поддержание"
        }
    }

    var caloriesFactor: Double {
        switch self {
        case .bulk: 1.15
        case .cut: 0.82
        case .maintain: 1.0
        }
    }
}

enum SplitType: String, Codable, CaseIterable, Identifiable {
    case ppl = "PPL"
    case upperLower = "UPPER_LOWER"
    case fullBody = "FULL_BODY"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .ppl: "Ноги / Жим / Тяга"
        case .upperLower: "Верх / Низ"
        case .fullBody: "Фуллбоди"
        }
    }

    var descriptionRu: String {
        switch self {
        case .ppl: "День ног · Грудь и плечи · Спина и руки"
        case .upperLower: "Верх тела · День ног (чередование)"
        case .fullBody: "Всё тело за тренировку (A / B)"
        }
    }
}

enum ExerciseCategory: String, Codable, CaseIterable, Identifiable {
    case upper = "UPPER"
    case lower = "LOWER"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .upper: "Верх"
        case .lower: "Низ"
        }
    }
}

enum SplitTag: String, Codable, CaseIterable {
    case legs = "LEGS"
    case push = "PUSH"
    case pull = "PULL"
}

enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast = "BREAKFAST"
    case lunch = "LUNCH"
    case snack = "SNACK"
    case dinner = "DINNER"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .breakfast: "ЗАВТРАК"
        case .lunch: "ОБЕД"
        case .snack: "ПЕРЕКУС"
        case .dinner: "УЖИН"
        }
    }

    var chipRu: String {
        switch self {
        case .breakfast: "Завтрак"
        case .lunch: "Обед"
        case .snack: "Перекус"
        case .dinner: "Ужин"
        }
    }
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case ru = "ru"
    case en = "en"
    case uz = "uz"
    case tr = "tr"
    case kg = "kg"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ru: "Русский"
        case .en: "English"
        case .uz: "O'zbekcha"
        case .tr: "Türkçe"
        case .kg: "Кыргызча"
        }
    }

    var localeIdentifier: String {
        switch self {
        case .ru: "ru_RU"
        case .en: "en_US"
        case .uz: "uz_UZ"
        case .tr: "tr_TR"
        case .kg: "ky_KG"
        }
    }
}

enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case kg = "kg"
    case lb = "lb"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .kg: "Килограммы (кг)"
        case .lb: "Фунты (lb)"
        }
    }

    func symbol(lang: AppLanguage) -> String {
        switch self {
        case .kg: lang == .en ? "kg" : "кг"
        case .lb: "lb"
        }
    }
}

enum HeightUnit: String, Codable, CaseIterable, Identifiable {
    case cm = "cm"
    case ft = "ft"

    var id: String { rawValue }

    var labelRu: String {
        switch self {
        case .cm: "Сантиметры (см)"
        case .ft: "Футы и дюймы (ft / in)"
        }
    }
}

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case dark = "dark"
    case light = "light"
    case system = "system"

    var id: String { rawValue }
}

enum MusicFilter: String, CaseIterable, Identifiable {
    case all
    case favorites
    case recent
    case alpha

    var id: String { rawValue }
}

enum MusicRepeatMode: String, Codable, CaseIterable {
    case off
    case all
    case one
}

struct AppSettings: Codable, Equatable {
    var language: AppLanguage = .ru
    var weightUnit: WeightUnit = .kg
    var heightUnit: HeightUnit = .cm
    var theme: AppTheme = .dark
    var remindersEnabled: Bool = false
    var reminderHour: Int = 19
    var reminderMinute: Int = 0
}

enum MainTab: Hashable {
    case overview
    case plan
    case records
    case nutrition
    case music
}

struct UserProfile: Codable, Equatable {
    var name: String
    var bodyWeightKg: Double
    var heightCm: Double
    var avatarFileName: String?
    var goal: FitnessGoal
    var splitType: SplitType
    var createdEpochDay: Int
    var nextSplitIndex: Int
    var targetCalories: Int
    var targetProteinG: Int
    var targetFatG: Int
    var targetCarbsG: Int
    var trainingDayBonusEnabled: Bool
    var onboardingCompleted: Bool

    init(
        name: String,
        bodyWeightKg: Double,
        heightCm: Double = 178,
        avatarFileName: String? = nil,
        goal: FitnessGoal,
        splitType: SplitType = .ppl,
        createdEpochDay: Int,
        nextSplitIndex: Int,
        targetCalories: Int,
        targetProteinG: Int,
        targetFatG: Int,
        targetCarbsG: Int,
        trainingDayBonusEnabled: Bool,
        onboardingCompleted: Bool
    ) {
        self.name = name
        self.bodyWeightKg = bodyWeightKg
        self.heightCm = heightCm
        self.avatarFileName = avatarFileName
        self.goal = goal
        self.splitType = splitType
        self.createdEpochDay = createdEpochDay
        self.nextSplitIndex = nextSplitIndex
        self.targetCalories = targetCalories
        self.targetProteinG = targetProteinG
        self.targetFatG = targetFatG
        self.targetCarbsG = targetCarbsG
        self.trainingDayBonusEnabled = trainingDayBonusEnabled
        self.onboardingCompleted = onboardingCompleted
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        bodyWeightKg = try c.decode(Double.self, forKey: .bodyWeightKg)
        heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm) ?? 178
        avatarFileName = try c.decodeIfPresent(String.self, forKey: .avatarFileName)
        goal = try c.decode(FitnessGoal.self, forKey: .goal)
        splitType = try c.decodeIfPresent(SplitType.self, forKey: .splitType) ?? .ppl
        createdEpochDay = try c.decode(Int.self, forKey: .createdEpochDay)
        nextSplitIndex = try c.decodeIfPresent(Int.self, forKey: .nextSplitIndex) ?? 0
        targetCalories = try c.decode(Int.self, forKey: .targetCalories)
        targetProteinG = try c.decode(Int.self, forKey: .targetProteinG)
        targetFatG = try c.decode(Int.self, forKey: .targetFatG)
        targetCarbsG = try c.decode(Int.self, forKey: .targetCarbsG)
        trainingDayBonusEnabled = try c.decodeIfPresent(Bool.self, forKey: .trainingDayBonusEnabled) ?? true
        onboardingCompleted = try c.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? false
    }
}

struct Exercise: Codable, Identifiable, Equatable {
    var id: Int64
    var name: String
    var category: ExerciseCategory
    var splitTag: SplitTag
    var isCore: Bool
    var prWeightKg: Double
    var prDeltaKg: Double
    var currentWorkingWeightKg: Double
    var targetSets: Int
    var targetRepsMin: Int
    var targetRepsMax: Int
    var stallCount: Int
    var sortOrder: Int
}

struct PrEntry: Codable, Identifiable, Equatable {
    var id: Int64
    var exerciseId: Int64
    var weightKg: Double
    var reps: Int
    var estimated1RmKg: Double
    var recordedAtEpochMs: Int64
}

struct CompletedSetRecord: Codable, Equatable, Hashable {
    var weightKg: Double
    var reps: Int
}

struct CompletedExerciseDetail: Codable, Identifiable, Equatable {
    var id: String
    var exerciseName: String
    var sets: [CompletedSetRecord]
    var volumeKg: Double
    var isNewPr: Bool
}

struct WorkoutSession: Codable, Identifiable, Equatable {
    var id: Int64
    var splitTitle: String
    var splitIndex: Int
    var startedAtEpochMs: Int64
    var durationSec: Int
    var totalVolumeKg: Double
    var epochDay: Int
    var details: [CompletedExerciseDetail]

    init(
        id: Int64,
        splitTitle: String,
        splitIndex: Int,
        startedAtEpochMs: Int64,
        durationSec: Int,
        totalVolumeKg: Double,
        epochDay: Int,
        details: [CompletedExerciseDetail] = []
    ) {
        self.id = id
        self.splitTitle = splitTitle
        self.splitIndex = splitIndex
        self.startedAtEpochMs = startedAtEpochMs
        self.durationSec = durationSec
        self.totalVolumeKg = totalVolumeKg
        self.epochDay = epochDay
        self.details = details
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int64.self, forKey: .id)
        splitTitle = try c.decode(String.self, forKey: .splitTitle)
        splitIndex = try c.decode(Int.self, forKey: .splitIndex)
        startedAtEpochMs = try c.decode(Int64.self, forKey: .startedAtEpochMs)
        durationSec = try c.decode(Int.self, forKey: .durationSec)
        totalVolumeKg = try c.decode(Double.self, forKey: .totalVolumeKg)
        epochDay = try c.decode(Int.self, forKey: .epochDay)
        details = try c.decodeIfPresent([CompletedExerciseDetail].self, forKey: .details) ?? []
    }
}

struct PlannedExerciseItem: Codable, Identifiable, Equatable {
    var id: String
    var exerciseId: Int64?
    var name: String
    var sets: Int
    var repsMin: Int
    var repsMax: Int
    var targetWeightKg: Double
}

struct WeeklyPlanDay: Codable, Identifiable, Equatable {
    var id: Int // 0 = Mon ... 6 = Sun
    var title: String
    var isRestDay: Bool
    var estimatedMinutes: Int
    var exercises: [PlannedExerciseItem]
    var completedEpochDay: Int?
}

struct WorkoutSetTemplate: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var estimatedMinutes: Int
    var exercises: [PlannedExerciseItem]
}

struct MealEntry: Codable, Identifiable, Equatable {
    var id: Int64
    var epochDay: Int
    var mealType: MealType
    var title: String
    var timeText: String
    var calories: Int
    var proteinG: Int
    var fatG: Int
    var carbsG: Int
}

struct SavedMealTemplate: Codable, Identifiable, Equatable {
    var id: String
    var mealType: MealType
    var title: String
    var calories: Int
    var proteinG: Int
    var fatG: Int
    var carbsG: Int
    var lastUsedAtMs: Int64
}

struct TrackItem: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var artist: String
    var durationSec: Int
    var colorIndex: Int
    var fileName: String
    var originalFileName: String
    var fileSizeBytes: Int64
    var favorite: Bool
    var addedAtMs: Int64
    var lastPlayedAtMs: Int64?

    init(
        id: String,
        title: String,
        artist: String,
        durationSec: Int,
        colorIndex: Int,
        fileName: String,
        originalFileName: String,
        fileSizeBytes: Int64,
        favorite: Bool = false,
        addedAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        lastPlayedAtMs: Int64? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.durationSec = durationSec
        self.colorIndex = colorIndex
        self.fileName = fileName
        self.originalFileName = originalFileName
        self.fileSizeBytes = fileSizeBytes
        self.favorite = favorite
        self.addedAtMs = addedAtMs
        self.lastPlayedAtMs = lastPlayedAtMs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let stringId = try? c.decode(String.self, forKey: .id) {
            id = stringId
        } else {
            id = String((try? c.decode(Int64.self, forKey: .id)) ?? 0)
        }
        title = try c.decode(String.self, forKey: .title)
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? "Локальный файл"
        durationSec = try c.decodeIfPresent(Int.self, forKey: .durationSec) ?? 0
        colorIndex = try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0
        fileName = try c.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        originalFileName = try c.decodeIfPresent(String.self, forKey: .originalFileName) ?? fileName
        fileSizeBytes = try c.decodeIfPresent(Int64.self, forKey: .fileSizeBytes) ?? 0
        favorite = try c.decodeIfPresent(Bool.self, forKey: .favorite) ?? false
        addedAtMs = try c.decodeIfPresent(Int64.self, forKey: .addedAtMs) ?? 0
        lastPlayedAtMs = try c.decodeIfPresent(Int64.self, forKey: .lastPlayedAtMs)
    }
}

struct PlannedWorkout: Equatable, Identifiable {
    let id: String
    let splitTitle: String
    let splitIndex: Int
    let dayIndex: Int?
    let estimatedDurationLabel: String
    let exercises: [Exercise]

    init(
        id: String = UUID().uuidString,
        splitTitle: String,
        splitIndex: Int,
        dayIndex: Int? = nil,
        estimatedDurationLabel: String,
        exercises: [Exercise]
    ) {
        self.id = id
        self.splitTitle = splitTitle
        self.splitIndex = splitIndex
        self.dayIndex = dayIndex
        self.estimatedDurationLabel = estimatedDurationLabel
        self.exercises = exercises
    }
}

struct EffectiveNutritionTargets: Equatable {
    let baseCalories: Int
    let bonusCalories: Int
    let totalCalories: Int
    let proteinG: Int
    let fatG: Int
    let carbsG: Int
}

struct WeeklyActivityStats: Equatable {
    let workoutsThisWeek: Int
    let weeklyVolumeKg: Double
    let streakDays: Int
    let programDayNumber: Int
}

struct ActiveSetState: Codable, Identifiable, Equatable {
    var id: UUID
    var setNumber: Int
    var weightKg: Double
    var reps: Int
    var completed: Bool

    init(
        id: UUID = UUID(),
        setNumber: Int,
        weightKg: Double,
        reps: Int,
        completed: Bool = false
    ) {
        self.id = id
        self.setNumber = setNumber
        self.weightKg = weightKg
        self.reps = reps
        self.completed = completed
    }
}

struct ActiveWorkoutExercise: Codable, Identifiable, Equatable {
    var id: Int64 { exercise.id }
    let exercise: Exercise
    var sets: [ActiveSetState]
}

struct PausedWorkoutDraft: Codable, Equatable {
    var splitTitle: String
    var splitIndex: Int
    var dayIndex: Int?
    var startedAtMs: Int64
    var pausedAtMs: Int64
    var elapsedSec: Int
    var exercises: [ActiveWorkoutExercise]

    var completedSets: Int {
        exercises.reduce(0) { $0 + $1.sets.filter(\.completed).count }
    }

    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }
}

enum WorkoutLaunchTarget: Identifiable, Equatable {
    case fresh(PlannedWorkout)
    case resume(PausedWorkoutDraft)

    var id: String {
        switch self {
        case .fresh(let planned): "fresh-\(planned.id)"
        case .resume(let draft): "resume-\(draft.startedAtMs)"
        }
    }
}

struct ProgressionResult: Identifiable, Equatable {
    var id: Int64 { exerciseId }
    let exerciseId: Int64
    let exerciseName: String
    let previousWorkingWeightKg: Double
    let newWorkingWeightKg: Double
    let newStallCount: Int
    let previousPrKg: Double
    let newPrKg: Double
    let prDeltaKg: Double
    let isNewPr: Bool
    let reason: String
}

struct WorkoutSummary: Identifiable, Equatable {
    let id = UUID()
    let splitTitle: String
    let durationSec: Int
    let totalVolumeKg: Double
    let completedSets: Int
    let progressions: [ProgressionResult]
    let calorieBonusGranted: Int
}

struct AwardStatus: Identifiable, Equatable {
    let id: String
    let symbol: String
    let titleKey: String
    let descKey: String
    let unlocked: Bool
    let progressText: String
}

struct IronAppSnapshot: Codable {
    var version: Int = 3
    var nextId: Int64 = 100
    var profile: UserProfile?
    var settings: AppSettings = AppSettings()
    var exercises: [Exercise] = []
    var prHistory: [PrEntry] = []
    var sessions: [WorkoutSession] = []
    var weeklyPlan: [WeeklyPlanDay] = []
    var workoutSets: [WorkoutSetTemplate] = []
    var pausedWorkout: PausedWorkoutDraft?
    var visitedEpochDays: [Int] = []
    var streakGoalDays: Int = 7
    var meals: [MealEntry] = []
    var favoriteMeals: [SavedMealTemplate] = []
    var recentMeals: [SavedMealTemplate] = []
    var tracks: [TrackItem] = []

    init(
        version: Int = 3,
        nextId: Int64 = 100,
        profile: UserProfile? = nil,
        settings: AppSettings = AppSettings(),
        exercises: [Exercise] = [],
        prHistory: [PrEntry] = [],
        sessions: [WorkoutSession] = [],
        weeklyPlan: [WeeklyPlanDay] = [],
        workoutSets: [WorkoutSetTemplate] = [],
        pausedWorkout: PausedWorkoutDraft? = nil,
        visitedEpochDays: [Int] = [],
        streakGoalDays: Int = 7,
        meals: [MealEntry] = [],
        favoriteMeals: [SavedMealTemplate] = [],
        recentMeals: [SavedMealTemplate] = [],
        tracks: [TrackItem] = []
    ) {
        self.version = version
        self.nextId = nextId
        self.profile = profile
        self.settings = settings
        self.exercises = exercises
        self.prHistory = prHistory
        self.sessions = sessions
        self.weeklyPlan = weeklyPlan
        self.workoutSets = workoutSets
        self.pausedWorkout = pausedWorkout
        self.visitedEpochDays = visitedEpochDays
        self.streakGoalDays = streakGoalDays
        self.meals = meals
        self.favoriteMeals = favoriteMeals
        self.recentMeals = recentMeals
        self.tracks = tracks
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        nextId = try c.decodeIfPresent(Int64.self, forKey: .nextId) ?? 100
        profile = try c.decodeIfPresent(UserProfile.self, forKey: .profile)
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        exercises = try c.decodeIfPresent([Exercise].self, forKey: .exercises) ?? []
        prHistory = try c.decodeIfPresent([PrEntry].self, forKey: .prHistory) ?? []
        sessions = try c.decodeIfPresent([WorkoutSession].self, forKey: .sessions) ?? []
        weeklyPlan = try c.decodeIfPresent([WeeklyPlanDay].self, forKey: .weeklyPlan) ?? []
        workoutSets = try c.decodeIfPresent([WorkoutSetTemplate].self, forKey: .workoutSets) ?? []
        pausedWorkout = try c.decodeIfPresent(PausedWorkoutDraft.self, forKey: .pausedWorkout)
        visitedEpochDays = try c.decodeIfPresent([Int].self, forKey: .visitedEpochDays) ?? []
        streakGoalDays = try c.decodeIfPresent(Int.self, forKey: .streakGoalDays) ?? 7
        meals = try c.decodeIfPresent([MealEntry].self, forKey: .meals) ?? []
        favoriteMeals = try c.decodeIfPresent([SavedMealTemplate].self, forKey: .favoriteMeals) ?? []
        recentMeals = try c.decodeIfPresent([SavedMealTemplate].self, forKey: .recentMeals) ?? []
        tracks = try c.decodeIfPresent([TrackItem].self, forKey: .tracks) ?? []
    }
}
