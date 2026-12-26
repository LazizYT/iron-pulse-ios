import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let profile: UserProfile

    @State private var showEditProfile = false
    @State private var showLanguageSheet = false
    @State private var showUnitsSheet = false
    @State private var showStorageSheet = false

    private var lang: AppLanguage { store.lang }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = store.snapshot.settings.reminderHour
                comps.minute = store.snapshot.settings.reminderMinute
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                store.updateSettings {
                    $0.reminderHour = comps.hour ?? 19
                    $0.reminderMinute = comps.minute ?? 0
                }
                store.scheduleWorkoutReminder()
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                // Clean Profile Header Card (ONLY Name, Photo, Weight, Height, Goal)
                Section {
                    Button {
                        showEditProfile = true
                    } label: {
                        HStack(spacing: 14) {
                            profileAvatar(size: 56)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile.name)
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                Text("\(IronL10n.formatWeight(profile.bodyWeightKg, unit: store.weightUnit, lang: lang)) · \(IronL10n.formatHeight(profile.heightCm, unit: store.heightUnit, lang: lang)) · \(IronL10n.goalLabel(profile.goal, lang))")
                                    .font(.system(size: 12))
                                    .foregroundStyle(IronColors.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(IronColors.textMuted)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }

                // Preferences
                Section {
                    Button {
                        showEditProfile = true
                    } label: {
                        settingsRow(icon: "person.fill", title: IronL10n.t("edit_profile", lang), value: profile.name)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showLanguageSheet = true
                    } label: {
                        settingsRow(icon: "globe", title: IronL10n.t("app_language", lang), value: lang.displayName)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showUnitsSheet = true
                    } label: {
                        settingsRow(
                            icon: "ruler",
                            title: IronL10n.t("units", lang),
                            value: "\(store.weightUnit.symbol(lang: lang)) / \(store.heightUnit.rawValue)"
                        )
                    }
                    .buttonStyle(.plain)

                    HStack {
                        Image(systemName: "circle.lefthalf.filled")
                            .foregroundStyle(IronColors.lime)
                            .frame(width: 24)
                        Text(IronL10n.t("theme", lang))
                            .foregroundStyle(IronColors.textPrimary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { store.snapshot.settings.theme },
                            set: { newTheme in store.updateSettings { $0.theme = newTheme } }
                        )) {
                            ForEach(AppTheme.allCases) { theme in
                                Text(IronL10n.themeLabel(theme, lang)).tag(theme)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(IronColors.lime)
                    }
                }

                // Reminders
                Section {
                    Toggle(isOn: Binding(
                        get: { store.snapshot.settings.remindersEnabled },
                        set: { enabled in
                            store.updateSettings { $0.remindersEnabled = enabled }
                            store.scheduleWorkoutReminder()
                        }
                    )) {
                        Label(IronL10n.t("reminders", lang), systemImage: "bell.fill")
                    }
                    .tint(IronColors.lime)

                    if store.snapshot.settings.remindersEnabled {
                        DatePicker("Время", selection: reminderTimeBinding, displayedComponents: .hourAndMinute)
                    }
                }

                // Local Storage
                Section {
                    Button {
                        showStorageSheet = true
                    } label: {
                        settingsRow(icon: "externaldrive.fill", title: IronL10n.t("local_storage", lang), value: "JSON")
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(IronL10n.t("settings_title", lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
            .sheet(isPresented: $showEditProfile) {
                EditProfileSheet(store: store, profile: profile)
            }
            .sheet(isPresented: $showLanguageSheet) {
                LanguagePickerSheet(store: store)
            }
            .sheet(isPresented: $showUnitsSheet) {
                UnitsPickerSheet(store: store)
            }
            .sheet(isPresented: $showStorageSheet) {
                LocalStorageSheet(store: store, onResetDone: { dismiss() })
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }

    private func profileAvatar(size: CGFloat) -> some View {
        Group {
            if let img = store.avatarImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(IronColors.limeButtonBg)
                    .frame(width: size, height: size)
                    .overlay(
                        Text(String(profile.name.prefix(1)).uppercased())
                            .font(.system(size: size * 0.44, weight: .heavy))
                            .foregroundStyle(IronColors.limeButtonFg)
                    )
            }
        }
    }

    private func settingsRow(icon: String, title: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(IronColors.lime)
                .frame(width: 24)
            Text(title)
                .foregroundStyle(IronColors.textPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 13))
                .foregroundStyle(IronColors.textSecondary)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(IronColors.textMuted)
        }
    }
}

/// Strictly contains ONLY: Photo, Name, Body Weight, Height, Goal, Bonus toggle, Macro targets + Recalc.
private struct EditProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let profile: UserProfile

    @State private var name = ""
    @State private var weightText = ""
    @State private var heightText = ""
    @State private var goal: FitnessGoal = .bulk
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var fatText = ""
    @State private var carbsText = ""
    @State private var bonusEnabled = true
    @State private var selectedPhotoItem: PhotosPickerItem?

    private var lang: AppLanguage { store.lang }

    var body: some View {
        NavigationStack {
            Form {
                Section("Фото и имя") {
                    HStack(spacing: 14) {
                        if let img = store.avatarImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                        } else {
                            Circle()
                                .fill(IronColors.limeButtonBg)
                                .frame(width: 60, height: 60)
                                .overlay(
                                    Text(String(name.prefix(1)).uppercased())
                                        .font(.system(size: 26, weight: .heavy))
                                        .foregroundStyle(IronColors.limeButtonFg)
                                )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Text("Выбрать фото")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(IronColors.lime)
                            }
                            if store.avatarImage != nil {
                                Button("Удалить фото", role: .destructive) {
                                    store.removeAvatar()
                                }
                                .font(.system(size: 12))
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    TextField("Имя", text: $name)
                }

                Section("Параметры и цель") {
                    TextField("Вес тела (\(store.weightUnit.symbol(lang: lang)))", text: $weightText)
                        .keyboardType(.decimalPad)
                    TextField("Рост (см)", text: $heightText)
                        .keyboardType(.numberPad)
                    Picker("Цель", selection: $goal) {
                        ForEach(FitnessGoal.allCases) { g in
                            Text(IronL10n.goalLabel(g, lang)).tag(g)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Бонус калорий в день тренировки", isOn: $bonusEnabled)
                        .tint(IronColors.lime)
                }

                Section("Целевое КБЖУ") {
                    TextField("Калории", text: $caloriesText).keyboardType(.numberPad)
                    TextField("Белки (г)", text: $proteinText).keyboardType(.numberPad)
                    TextField("Жиры (г)", text: $fatText).keyboardType(.numberPad)
                    TextField("Углеводы (г)", text: $carbsText).keyboardType(.numberPad)

                    Button("Пересчитать КБЖУ") {
                        let rawW = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 80
                        let kg = IronL10n.kgFromDisplay(rawW, unit: store.weightUnit)
                        let targets = AdaptiveEngine.calculateBaseTargets(bodyWeightKg: kg, goal: goal)
                        caloriesText = "\(targets.calories)"
                        proteinText = "\(targets.proteinG)"
                        fatText = "\(targets.fatG)"
                        carbsText = "\(targets.carbsG)"
                    }
                    .foregroundStyle(IronColors.lime)
                }
            }
            .navigationTitle(IronL10n.t("edit_profile", lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let rawW = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? IronL10n.displayWeightValue(profile.bodyWeightKg, unit: store.weightUnit)
                        let kg = IronL10n.kgFromDisplay(rawW, unit: store.weightUnit)
                        let cm = Double(heightText) ?? profile.heightCm
                        var updated = profile
                        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? profile.name : name.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.bodyWeightKg = kg
                        updated.heightCm = min(230, max(120, cm))
                        updated.goal = goal
                        updated.targetCalories = max(1200, Int(caloriesText) ?? profile.targetCalories)
                        updated.targetProteinG = max(40, Int(proteinText) ?? profile.targetProteinG)
                        updated.targetFatG = max(20, Int(fatText) ?? profile.targetFatG)
                        updated.targetCarbsG = max(30, Int(carbsText) ?? profile.targetCarbsG)
                        updated.trainingDayBonusEnabled = bonusEnabled
                        store.updateProfile(updated)
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                }
            }
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            store.saveAvatarData(data)
                        }
                    }
                }
            }
            .onAppear {
                name = profile.name
                weightText = IronL10n.formatWeight(profile.bodyWeightKg, unit: store.weightUnit, lang: lang, includeUnit: false)
                heightText = "\(Int(profile.heightCm.rounded()))"
                goal = profile.goal
                caloriesText = "\(profile.targetCalories)"
                proteinText = "\(profile.targetProteinG)"
                fatText = "\(profile.targetFatG)"
                carbsText = "\(profile.targetCarbsG)"
                bonusEnabled = profile.trainingDayBonusEnabled
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

private struct LanguagePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(AppLanguage.allCases) { item in
                    Button {
                        store.updateSettings { $0.language = item }
                        dismiss()
                    } label: {
                        HStack {
                            Text(item.displayName)
                                .foregroundStyle(IronColors.textPrimary)
                            Spacer()
                            if store.lang == item {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(IronColors.lime)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(IronL10n.t("app_language", store.lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

private struct UnitsPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore

    var body: some View {
        NavigationStack {
            Form {
                Section("Вес") {
                    Picker("Вес", selection: Binding(
                        get: { store.weightUnit },
                        set: { newVal in store.updateSettings { $0.weightUnit = newVal } }
                    )) {
                        ForEach(WeightUnit.allCases) { u in
                            Text(u.labelRu).tag(u)
                        }
                    }
                    .pickerStyle(.inline)
                }
                Section("Рост") {
                    Picker("Рост", selection: Binding(
                        get: { store.heightUnit },
                        set: { newVal in store.updateSettings { $0.heightUnit = newVal } }
                    )) {
                        ForEach(HeightUnit.allCases) { u in
                            Text(u.labelRu).tag(u)
                        }
                    }
                    .pickerStyle(.inline)
                }
            }
            .navigationTitle(IronL10n.t("units", store.lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

private struct LocalStorageSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let onResetDone: () -> Void

    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc = JsonBackupDocument(data: Data())
    @State private var showResetConfirm = false

    var body: some View {
        NavigationStack {
            List {
                Section("Резервная копия") {
                    Button("Экспортировать JSON-бэкап") {
                        if let data = store.exportBackupData() {
                            exportDoc = JsonBackupDocument(data: data)
                            showExporter = true
                        }
                    }
                    Button("Импортировать JSON-бэкап") {
                        showImporter = true
                    }
                }

                Section("Данные") {
                    Button("Загрузить демо-данные") {
                        store.loadDemoShowcase()
                        dismiss()
                    }
                    Button("Сбросить все данные", role: .destructive) {
                        showResetConfirm = true
                    }
                }
            }
            .navigationTitle(IronL10n.t("local_storage", store.lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDoc,
                contentType: .json,
                defaultFilename: "iron_pulse_backup.json"
            ) { _ in }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json]
            ) { result in
                if case .success(let url) = result {
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        _ = store.importBackupData(data)
                    }
                }
            }
            .alert("Сбросить все данные?", isPresented: $showResetConfirm) {
                Button("Отмена", role: .cancel) {}
                Button("Сбросить", role: .destructive) {
                    store.resetAllData()
                    dismiss()
                    onResetDone()
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

struct JsonBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
