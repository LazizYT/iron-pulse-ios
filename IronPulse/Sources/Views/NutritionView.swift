import SwiftUI

struct NutritionView: View {
    let store: IronStore
    let profile: UserProfile
    let onOpenSettings: () -> Void

    @State private var showAddSheet = false
    @State private var editingMeal: MealEntry?

    private var lang: AppLanguage { store.lang }
    private var today: Int { IronFormatters.currentEpochDay() }

    private var todayMeals: [MealEntry] {
        store.snapshot.meals
            .filter { $0.epochDay == today }
            .sorted { $0.id > $1.id }
    }

    private var effectiveTargets: EffectiveNutritionTargets {
        let todaySessions = store.snapshot.sessions.filter { $0.epochDay == today }
        let vol = todaySessions.reduce(0.0) { $0 + $1.totalVolumeKg }
        return AdaptiveEngine.calculateEffectiveTargets(
            profile: profile,
            workedOutOnDate: !todaySessions.isEmpty,
            workoutVolumeKg: vol
        )
    }

    private var eatenCalories: Int { todayMeals.reduce(0) { $0 + $1.calories } }
    private var eatenProtein: Int { todayMeals.reduce(0) { $0 + $1.proteinG } }
    private var eatenFat: Int { todayMeals.reduce(0) { $0 + $1.fatG } }
    private var eatenCarbs: Int { todayMeals.reduce(0) { $0 + $1.carbsG } }

    /// Strictly user-created favorites and auto-remembered recents (ZERO hardcoded meals).
    private var savedTemplates: [(template: SavedMealTemplate, isFavorite: Bool)] {
        let favTitles = Set(store.snapshot.favoriteMeals.map { $0.title.lowercased() })
        var items: [(SavedMealTemplate, Bool)] = store.snapshot.favoriteMeals.map { ($0, true) }
        for recent in store.snapshot.recentMeals where !favTitles.contains(recent.title.lowercased()) {
            items.append((recent, false))
        }
        return items
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                IronBrandHeader(
                    subtitle: IronL10n.t("nutrition_subtitle", lang),
                    title: IronL10n.t("nutrition_title", lang),
                    actionLabel: IronL10n.t("meal_btn", lang),
                    actionSymbol: "plus",
                    onAction: { showAddSheet = true },
                    onSettings: onOpenSettings
                )

                // Calories & Macros Summary Card
                IronCard {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(IronFormatters.spacedInt(max(0, effectiveTargets.totalCalories - eatenCalories)))
                                .font(.system(size: 36, weight: .heavy))
                                .foregroundStyle(IronColors.lime)
                            Text("\(IronL10n.t("remaining_kcal", lang)) ккал · \(eatenCalories) / \(effectiveTargets.totalCalories)")
                                .font(.system(size: 13))
                                .foregroundStyle(IronColors.textSecondary)
                        }
                        Spacer()
                        if effectiveTargets.bonusCalories > 0 {
                            IronPillBadge(text: "+\(effectiveTargets.bonusCalories) ккал")
                        }
                    }

                    let pct = min(1.0, Double(eatenCalories) / Double(max(1, effectiveTargets.totalCalories)))
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(IronColors.surfaceElevated)
                            Capsule()
                                .fill(IronColors.limeButtonBg)
                                .frame(width: geo.size.width * pct)
                        }
                    }
                    .frame(height: 8)
                    .padding(.top, 14)

                    HStack(spacing: 12) {
                        macroBar(label: IronL10n.t("protein", lang), value: eatenProtein, target: effectiveTargets.proteinG, color: IronColors.lime)
                        macroBar(label: IronL10n.t("fat", lang), value: eatenFat, target: effectiveTargets.fatG, color: IronColors.amber)
                        macroBar(label: IronL10n.t("carbs", lang), value: eatenCarbs, target: effectiveTargets.carbsG, color: IronColors.blue)
                    }
                    .padding(.top, 16)
                }

                // My Favorites & Recent (only rendered once user has logged/saved their own meals)
                if !savedTemplates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(IronL10n.t("fav_recent_title", lang))
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(IronColors.textSecondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(savedTemplates, id: \.template.id) { pair in
                                    let tmpl = pair.template
                                    HStack(spacing: 6) {
                                        Button {
                                            let df = DateFormatter()
                                            df.dateFormat = "HH:mm"
                                            store.saveMeal(
                                                MealEntry(
                                                    id: 0,
                                                    epochDay: today,
                                                    mealType: tmpl.mealType,
                                                    title: tmpl.title,
                                                    timeText: df.string(from: Date()),
                                                    calories: tmpl.calories,
                                                    proteinG: tmpl.proteinG,
                                                    fatG: tmpl.fatG,
                                                    carbsG: tmpl.carbsG
                                                ),
                                                saveAsFavorite: pair.isFavorite
                                            )
                                            store.toastMessage = "+ \(tmpl.title)"
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: pair.isFavorite ? "star.fill" : "clock")
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(pair.isFavorite ? IronColors.amber : IronColors.textSecondary)
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(tmpl.title)
                                                        .font(.system(size: 13, weight: .bold))
                                                        .foregroundStyle(IronColors.textPrimary)
                                                        .lineLimit(1)
                                                    Text("\(tmpl.calories) ккал · Б\(tmpl.proteinG)")
                                                        .font(.system(size: 10))
                                                        .foregroundStyle(IronColors.textSecondary)
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)

                                        if pair.isFavorite {
                                            Button {
                                                store.deleteFavoriteMeal(id: tmpl.id)
                                            } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(IronColors.textMuted)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(pair.isFavorite ? IronColors.amber.opacity(0.45) : IronColors.divider.opacity(0.7), lineWidth: 1)
                                    )
                                }
                            }
                        }
                    }
                }

                // Today's Meals List
                Text("СЕГОДНЯ")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(IronColors.textSecondary)

                if todayMeals.isEmpty {
                    IronCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(IronL10n.t("empty_meals", lang))
                                .font(.system(size: 14))
                                .foregroundStyle(IronColors.textSecondary)
                            Button {
                                showAddSheet = true
                            } label: {
                                Label(IronL10n.t("meal_btn", lang), systemImage: "plus")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(IronColors.limeButtonFg)
                                    .padding(.horizontal, 16)
                                    .frame(height: 40)
                                    .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    ForEach(todayMeals) { meal in
                        let isFav = store.isFavoriteMeal(title: meal.title)
                        IronCard(padding: 14) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        IronPillBadge(text: IronL10n.mealTypeLabel(meal.mealType, lang).uppercased())
                                        Text(meal.timeText)
                                            .font(.system(size: 11))
                                            .foregroundStyle(IronColors.textMuted)
                                    }
                                    Text(meal.title)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(IronColors.textPrimary)
                                    Text("\(meal.calories) ккал · Б \(meal.proteinG) · Ж \(meal.fatG) · У \(meal.carbsG)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(IronColors.textSecondary)
                                }
                                Spacer()
                                HStack(spacing: 6) {
                                    Button {
                                        store.toggleFavoriteMeal(SavedMealTemplate(
                                            id: UUID().uuidString,
                                            mealType: meal.mealType,
                                            title: meal.title,
                                            calories: meal.calories,
                                            proteinG: meal.proteinG,
                                            fatG: meal.fatG,
                                            carbsG: meal.carbsG,
                                            lastUsedAtMs: Int64(Date().timeIntervalSince1970 * 1000)
                                        ))
                                    } label: {
                                        Image(systemName: isFav ? "star.fill" : "star")
                                            .font(.system(size: 15))
                                            .foregroundStyle(isFav ? IronColors.amber : IronColors.textMuted)
                                            .frame(width: 32, height: 32)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        editingMeal = meal
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 14))
                                            .foregroundStyle(IronColors.textSecondary)
                                            .frame(width: 32, height: 32)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        store.deleteMeal(id: meal.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 14))
                                            .foregroundStyle(IronColors.danger)
                                            .frame(width: 32, height: 32)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 92)
        }
        .background(IronColors.bg)
        .sheet(isPresented: $showAddSheet) {
            MealEditorSheet(store: store, existing: nil)
        }
        .sheet(item: $editingMeal) { meal in
            MealEditorSheet(store: store, existing: meal)
        }
    }

    private func macroBar(label: String, value: Int, target: Int, color: Color) -> some View {
        let pct = min(1.0, Double(value) / Double(max(1, target)))
        return VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(IronColors.textSecondary)
            Text("\(value)/\(target) г")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(IronColors.textPrimary)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(IronColors.surfaceElevated)
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * pct)
                }
            }
            .frame(height: 5)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MealEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let existing: MealEntry?

    @State private var mealType: MealType = .lunch
    @State private var title = ""
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var fatText = ""
    @State private var carbsText = ""
    @State private var saveAsFavorite = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Приём пищи") {
                    Picker("Тип", selection: $mealType) {
                        ForEach(MealType.allCases) { type in
                            Text(IronL10n.mealTypeLabel(type, store.lang)).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    TextField("Название блюда", text: $title)
                }

                Section("КБЖУ") {
                    TextField("Калории (ккал)", text: $caloriesText).keyboardType(.numberPad)
                    TextField("Белки (г)", text: $proteinText).keyboardType(.numberPad)
                    TextField("Жиры (г)", text: $fatText).keyboardType(.numberPad)
                    TextField("Углеводы (г)", text: $carbsText).keyboardType(.numberPad)
                }

                Section {
                    Toggle(isOn: $saveAsFavorite) {
                        Label(IronL10n.t("save_to_fav", store.lang), systemImage: saveAsFavorite ? "star.fill" : "star")
                    }
                    .tint(IronColors.amber)
                }
            }
            .navigationTitle(existing == nil ? "Новый приём" : "Редактировать")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let df = DateFormatter()
                        df.dateFormat = "HH:mm"
                        let entry = MealEntry(
                            id: existing?.id ?? 0,
                            epochDay: existing?.epochDay ?? IronFormatters.currentEpochDay(),
                            mealType: mealType,
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            timeText: existing?.timeText ?? df.string(from: Date()),
                            calories: max(0, Int(caloriesText) ?? 0),
                            proteinG: max(0, Int(proteinText) ?? 0),
                            fatG: max(0, Int(fatText) ?? 0),
                            carbsG: max(0, Int(carbsText) ?? 0)
                        )
                        store.saveMeal(entry, saveAsFavorite: saveAsFavorite)
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    mealType = existing.mealType
                    title = existing.title
                    caloriesText = "\(existing.calories)"
                    proteinText = "\(existing.proteinG)"
                    fatText = "\(existing.fatG)"
                    carbsText = "\(existing.carbsG)"
                    saveAsFavorite = store.isFavoriteMeal(title: existing.title)
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}
