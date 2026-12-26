import SwiftUI

struct PlanView: View {
    let store: IronStore
    let onOpenSettings: () -> Void
    let onStartWorkout: (PlannedWorkout) -> Void
    let onResumeWorkout: (PausedWorkoutDraft) -> Void

    @State private var selectedDayIndex: Int = IronFormatters.mondayBasedWeekdayIndex()
    @State private var targetedDayIndex: Int?
    @State private var isDetailDropTargeted = false
    @State private var showAddExerciseSheet = false
    @State private var editingSet: WorkoutSetTemplate?
    @State private var showCreateSetSheet = false
    @State private var assignSetTarget: WorkoutSetTemplate?

    private var lang: AppLanguage { store.lang }
    private var weekdays: [String] { IronL10n.weekdaysShort(lang) }
    private var todayEpoch: Int { IronFormatters.currentEpochDay() }

    private var selectedDay: WeeklyPlanDay {
        store.snapshot.weeklyPlan.first(where: { $0.id == selectedDayIndex }) ??
            WeeklyPlanDay(id: selectedDayIndex, title: IronL10n.t("rest_day", lang), isRestDay: true, estimatedMinutes: 0, exercises: [], completedEpochDay: nil)
    }

    private var plannedDaysCount: Int {
        store.snapshot.weeklyPlan.filter { !$0.isRestDay && !$0.exercises.isEmpty }.count
    }

    private var completedDaysThisWeek: Int {
        store.snapshot.weeklyPlan.filter { day in
            guard let completed = day.completedEpochDay else { return false }
            return todayEpoch - completed < 7
        }.count
    }

    private var totalWeeklyExercises: Int {
        store.snapshot.weeklyPlan.reduce(0) { $0 + $1.exercises.count }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                IronBrandHeader(
                    subtitle: IronL10n.t("plan_subtitle", lang),
                    title: IronL10n.t("plan_title", lang),
                    actionLabel: IronL10n.t("new_set", lang),
                    actionSymbol: "plus",
                    onAction: { showCreateSetSheet = true },
                    onSettings: onOpenSettings
                )

                if let paused = store.snapshot.pausedWorkout {
                    PausedWorkoutBannerCard(
                        draft: paused,
                        lang: lang,
                        onResume: { onResumeWorkout(paused) },
                        onDiscard: { store.discardPausedWorkout() }
                    )
                }

                // Weekly summary card
                IronCard {
                    HStack {
                        summaryCell(value: "\(plannedDaysCount)", label: "дней в плане", color: IronColors.lime)
                        Spacer()
                        summaryCell(value: "\(completedDaysThisWeek)", label: IronL10n.t("done_badge", lang), color: IronColors.textPrimary)
                        Spacer()
                        summaryCell(value: "\(totalWeeklyExercises)", label: "упражнений", color: IronColors.textPrimary)
                    }
                }

                // My workout sets (drag-and-drop + 1-tap insert)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(IronL10n.t("my_sets", lang))
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(IronColors.textSecondary)
                        Spacer()
                        Text(IronL10n.t("sets_hint", lang))
                            .font(.system(size: 11))
                            .foregroundStyle(IronColors.textMuted)
                            .lineLimit(1)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(store.snapshot.workoutSets) { set in
                                setCard(set)
                                    .draggable(set.id)
                            }

                            Button {
                                showCreateSetSheet = true
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(IronColors.lime)
                                    Text(IronL10n.t("new_set", lang))
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(IronColors.textPrimary)
                                }
                                .frame(width: 96, height: 106)
                                .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(IronColors.divider, style: StrokeStyle(lineWidth: 1, dash: [4]))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // 7-day strip (Mon-Sun), accepts drag-drop of set IDs
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { idx in
                        let day = store.snapshot.weeklyPlan.first(where: { $0.id == idx })
                        let hasWorkout = !(day?.isRestDay ?? true) && !(day?.exercises.isEmpty ?? true)
                        let isDone = day?.completedEpochDay.map { todayEpoch - $0 < 7 } ?? false
                        let isSelected = selectedDayIndex == idx
                        let isTargeted = targetedDayIndex == idx

                        Button {
                            selectedDayIndex = idx
                        } label: {
                            VStack(spacing: 6) {
                                Text(weekdays[idx])
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(isSelected ? IronColors.limeButtonFg : IronColors.textSecondary)

                                if isDone {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(isSelected ? IronColors.limeButtonFg : IronColors.lime)
                                } else {
                                    Circle()
                                        .fill(hasWorkout ? (isSelected ? IronColors.limeButtonFg : IronColors.lime) : IronColors.textMuted.opacity(0.35))
                                        .frame(width: 6, height: 6)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 58)
                            .background(
                                isSelected ? IronColors.limeButtonBg : IronColors.surface,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isTargeted ? IronColors.lime : IronColors.divider.opacity(isSelected ? 0 : 0.7), lineWidth: isTargeted ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .dropDestination(for: String.self) { items, _ in
                            guard let setId = items.first else { return false }
                            store.applySetToDay(setId: setId, dayIndex: idx)
                            selectedDayIndex = idx
                            return true
                        } isTargeted: { targeted in
                            targetedDayIndex = targeted ? idx : (targetedDayIndex == idx ? nil : targetedDayIndex)
                        }
                    }
                }

                // Selected day detail card (also accepts drag-drop)
                IronCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(IronL10n.weekdayFull(selectedDayIndex, lang).uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(IronColors.textSecondary)
                            Text(selectedDay.isRestDay ? IronL10n.t("rest_day", lang) : selectedDay.title)
                                .font(.system(size: 22, weight: .heavy))
                                .foregroundStyle(IronColors.textPrimary)
                        }
                        Spacer()
                        if let completed = selectedDay.completedEpochDay, todayEpoch - completed < 7 {
                            IronPillBadge(text: "✓ \(IronL10n.t("done_badge", lang))")
                        } else if !selectedDay.isRestDay && selectedDay.estimatedMinutes > 0 {
                            IronPillBadge(text: "\(selectedDay.estimatedMinutes) мин")
                        }
                    }

                    if selectedDay.isRestDay || selectedDay.exercises.isEmpty {
                        Text("Перетащи сюда сет сверху или добавь упражнение вручную.")
                            .font(.system(size: 14))
                            .foregroundStyle(IronColors.textSecondary)
                            .padding(.top, 12)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(selectedDay.exercises) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(IronColors.textPrimary)
                                        Text("\(item.sets)×\(item.repsMin)–\(item.repsMax) · \(IronL10n.formatWeight(item.targetWeightKg, unit: store.weightUnit, lang: lang))")
                                            .font(.system(size: 12))
                                            .foregroundStyle(IronColors.textSecondary)
                                    }
                                    Spacer()
                                    Button {
                                        store.removeExerciseFromPlanDay(dayIndex: selectedDayIndex, itemId: item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 13))
                                            .foregroundStyle(IronColors.textMuted)
                                            .padding(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(IronColors.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        .padding(.top, 12)

                        Button {
                            let planned = AdaptiveEngine.buildWorkout(from: selectedDay, exercises: store.snapshot.exercises)
                            onStartWorkout(planned)
                        } label: {
                            Label(IronL10n.t("start_workout", lang), systemImage: "play.fill")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundStyle(IronColors.limeButtonFg)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 14)
                    }

                    HStack(spacing: 10) {
                        Button {
                            showAddExerciseSheet = true
                        } label: {
                            Label(IronL10n.t("add_exercise", lang), systemImage: "plus")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(IronColors.lime)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(IronColors.limeBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        if !selectedDay.isRestDay {
                            Button {
                                store.makePlanDayRest(dayIndex: selectedDayIndex)
                            } label: {
                                Text(IronL10n.t("make_rest_day", lang))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(IronColors.textSecondary)
                                    .padding(.horizontal, 12)
                                    .frame(height: 40)
                                    .background(IronColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 12)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(isDetailDropTargeted ? IronColors.lime : Color.clear, lineWidth: 2)
                )
                .dropDestination(for: String.self) { items, _ in
                    guard let setId = items.first else { return false }
                    store.applySetToDay(setId: setId, dayIndex: selectedDayIndex)
                    return true
                } isTargeted: { targeted in
                    isDetailDropTargeted = targeted
                }

                // Required Save Plan CTA
                Button {
                    store.saveWeeklyPlan()
                } label: {
                    Text(IronL10n.t("save_plan", lang))
                        .font(.system(size: 15, weight: .heavy))
                        .tracking(0.6)
                        .foregroundStyle(IronColors.limeButtonFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 92)
        }
        .background(IronColors.bg)
        .sheet(isPresented: $showAddExerciseSheet) {
            AddPlanExerciseSheet(store: store, dayIndex: selectedDayIndex)
        }
        .sheet(isPresented: $showCreateSetSheet) {
            WorkoutSetEditorSheet(store: store, existing: nil)
        }
        .sheet(item: $editingSet) { set in
            WorkoutSetEditorSheet(store: store, existing: set)
        }
        .confirmationDialog(
            assignSetTarget?.name ?? "",
            isPresented: Binding(
                get: { assignSetTarget != nil },
                set: { if !$0 { assignSetTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let set = assignSetTarget {
                ForEach(0..<7, id: \.self) { idx in
                    Button(IronL10n.weekdayFull(idx, lang)) {
                        store.applySetToDay(setId: set.id, dayIndex: idx)
                        selectedDayIndex = idx
                        assignSetTarget = nil
                    }
                }
            }
            Button("Отмена", role: .cancel) { assignSetTarget = nil }
        }
    }

    private func setCard(_ set: WorkoutSetTemplate) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(set.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(IronColors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Menu {
                    Button("Редактировать") { editingSet = set }
                    Button("Удалить", role: .destructive) { store.deleteWorkoutSet(id: set.id) }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12))
                        .foregroundStyle(IronColors.textSecondary)
                        .padding(4)
                }
            }

            Text("\(set.exercises.count) упр. · ~\(set.estimatedMinutes) мин")
                .font(.system(size: 11))
                .foregroundStyle(IronColors.textSecondary)

            Spacer(minLength: 0)

            Button {
                assignSetTarget = set
            } label: {
                Text(IronL10n.t("to_day", lang))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(IronColors.lime)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(IronColors.limeBg, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .frame(width: 158, height: 106, alignment: .leading)
        .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(IronColors.divider.opacity(0.8), lineWidth: 1)
        )
    }

    private func summaryCell(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(IronColors.textSecondary)
        }
    }
}

private struct AddPlanExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let dayIndex: Int

    @State private var name = ""
    @State private var setsText = "3"
    @State private var repsMinText = "8"
    @State private var repsMaxText = "10"
    @State private var weightText = "40"
    @State private var pickedExerciseId: Int64?

    var body: some View {
        NavigationStack {
            Form {
                if !store.snapshot.exercises.isEmpty {
                    Section("Из твоих упражнений") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.snapshot.exercises) { ex in
                                    IronFilterChip(
                                        title: ex.name,
                                        isSelected: pickedExerciseId == ex.id
                                    ) {
                                        pickedExerciseId = ex.id
                                        name = ex.name
                                        setsText = "\(ex.targetSets)"
                                        repsMinText = "\(ex.targetRepsMin)"
                                        repsMaxText = "\(ex.targetRepsMax)"
                                        weightText = IronL10n.formatWeight(ex.currentWorkingWeightKg, unit: store.weightUnit, lang: store.lang, includeUnit: false)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Параметры") {
                    TextField("Название упражнения", text: $name)
                    HStack {
                        TextField("Подходы", text: $setsText).keyboardType(.numberPad)
                        TextField("Мин. повт.", text: $repsMinText).keyboardType(.numberPad)
                        TextField("Макс. повт.", text: $repsMaxText).keyboardType(.numberPad)
                    }
                    TextField("Вес (\(store.weightUnit.symbol(lang: store.lang)))", text: $weightText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle(IronL10n.t("add_exercise", store.lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let rawW = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 20
                        let kg = IronL10n.kgFromDisplay(rawW, unit: store.weightUnit)
                        let item = PlannedExerciseItem(
                            id: UUID().uuidString,
                            exerciseId: pickedExerciseId,
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            sets: max(1, Int(setsText) ?? 3),
                            repsMin: max(1, Int(repsMinText) ?? 8),
                            repsMax: max(1, Int(repsMaxText) ?? 10),
                            targetWeightKg: kg
                        )
                        store.addExerciseToPlanDay(dayIndex: dayIndex, item: item)
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}

private struct WorkoutSetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let existing: WorkoutSetTemplate?

    @State private var name = ""
    @State private var items: [PlannedExerciseItem] = []
    @State private var selectedExerciseIds: Set<Int64> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Название сета") {
                    TextField("Например: День рук и плеч", text: $name)
                }

                Section("Выбери упражнения") {
                    ForEach(store.snapshot.exercises) { ex in
                        let checked = selectedExerciseIds.contains(ex.id)
                        Button {
                            if checked {
                                selectedExerciseIds.remove(ex.id)
                                items.removeAll { $0.exerciseId == ex.id }
                            } else {
                                selectedExerciseIds.insert(ex.id)
                                items.append(PlannedExerciseItem(
                                    id: UUID().uuidString,
                                    exerciseId: ex.id,
                                    name: ex.name,
                                    sets: ex.targetSets,
                                    repsMin: ex.targetRepsMin,
                                    repsMax: ex.targetRepsMax,
                                    targetWeightKg: ex.currentWorkingWeightKg
                                ))
                            }
                        } label: {
                            HStack {
                                Text(ex.name)
                                    .foregroundStyle(IronColors.textPrimary)
                                Spacer()
                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(checked ? IronColors.lime : IronColors.textMuted)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle(existing == nil ? "Новый сет" : "Редактировать сет")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let mins = max(25, items.reduce(0) { $0 + $1.sets } * 4)
                        let template = WorkoutSetTemplate(
                            id: existing?.id ?? UUID().uuidString,
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            estimatedMinutes: mins,
                            exercises: items
                        )
                        store.saveWorkoutSet(template)
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || items.isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    name = existing.name
                    items = existing.exercises
                    selectedExerciseIds = Set(existing.exercises.compactMap(\.exerciseId))
                }
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}
