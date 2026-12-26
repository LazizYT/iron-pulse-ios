import Charts
import SwiftUI

enum RecordFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case upper = "Верх"
    case lower = "Низ"

    var id: String { rawValue }
}

struct RecordsView: View {
    let store: IronStore
    let onOpenSettings: () -> Void

    @State private var filter: RecordFilter = .all
    @State private var showAddDialog = false
    @State private var selectedExercise: Exercise?

    private var lang: AppLanguage { store.lang }
    private var unit: WeightUnit { store.weightUnit }

    private var filteredExercises: [Exercise] {
        let sorted = store.snapshot.exercises.sorted { $0.sortOrder < $1.sortOrder }
        return switch filter {
        case .all: sorted
        case .upper: sorted.filter { $0.category == .upper }
        case .lower: sorted.filter { $0.category == .lower }
        }
    }

    private var bestLift: Exercise? {
        store.snapshot.exercises.max { $0.prWeightKg < $1.prWeightKg }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                IronBrandHeader(
                    subtitle: IronL10n.t("records_subtitle", lang),
                    title: IronL10n.t("records_title", lang),
                    actionLabel: IronL10n.t("exercise_btn", lang),
                    actionSymbol: "plus",
                    onAction: { showAddDialog = true },
                    onSettings: onOpenSettings
                )

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(max(store.snapshot.prHistory.count, store.snapshot.exercises.count))")
                            .font(.system(size: 30, weight: .heavy))
                            .foregroundStyle(IronColors.lime)
                        Text("рекордов")
                            .font(.system(size: 12))
                            .foregroundStyle(IronColors.textSecondary)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bestLift.map { IronL10n.formatWeight($0.prWeightKg, unit: unit, lang: lang) } ?? "0 \(unit.symbol(lang: lang))")
                            .font(.system(size: 30, weight: .heavy))
                            .foregroundStyle(IronColors.textPrimary)
                        Text(bestLift?.name.lowercased() ?? "нет данных")
                            .font(.system(size: 12))
                            .foregroundStyle(IronColors.textSecondary)
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 8) {
                    ForEach(RecordFilter.allCases) { item in
                        IronFilterChip(title: item.rawValue, isSelected: filter == item) {
                            filter = item
                        }
                    }
                }

                Text("БАЗОВЫЕ УПРАЖНЕНИЯ")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(IronColors.textSecondary)
                    .padding(.top, 4)

                ForEach(filteredExercises) { ex in
                    Button {
                        selectedExercise = ex
                    } label: {
                        IronCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 8) {
                                        Text(ex.name.uppercased())
                                            .font(.system(size: 11, weight: .bold))
                                            .tracking(0.6)
                                            .foregroundStyle(IronColors.textSecondary)
                                        if ex.prDeltaKg > 0 {
                                            IronPillBadge(text: "+\(IronL10n.formatWeight(ex.prDeltaKg, unit: unit, lang: lang))")
                                        }
                                    }
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(IronL10n.formatWeight(ex.prWeightKg, unit: unit, lang: lang))
                                            .font(.system(size: 26, weight: .heavy))
                                            .foregroundStyle(IronColors.textPrimary)
                                        Text("РЕКОРД")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(IronColors.textSecondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(IronColors.textMuted)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 92)
        }
        .background(IronColors.bg)
        .sheet(isPresented: $showAddDialog) {
            AddExerciseSheet(store: store) { name, cat, tag, prKg in
                store.addExercise(name: name, category: cat, splitTag: tag, prWeightKg: prKg)
                showAddDialog = false
            }
        }
        .sheet(item: $selectedExercise) { ex in
            let fresh = store.snapshot.exercises.first { $0.id == ex.id } ?? ex
            let history = store.snapshot.prHistory.filter { $0.exerciseId == fresh.id }
            ExerciseDetailSheet(
                store: store,
                exercise: fresh,
                history: history,
                onLogPr: { w, r in store.logManualPr(exerciseId: fresh.id, weightKg: w, reps: r) },
                onDelete: {
                    store.deleteExercise(id: fresh.id)
                    selectedExercise = nil
                }
            )
        }
    }
}

private struct AddExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let onAdd: (String, ExerciseCategory, SplitTag, Double) -> Void

    @State private var name = ""
    @State private var category: ExerciseCategory = .upper
    @State private var splitTag: SplitTag = .push
    @State private var prText = "60"

    var body: some View {
        NavigationStack {
            Form {
                Section("Упражнение") {
                    TextField("Название", text: $name)
                    TextField("Максимум (\(store.weightUnit.symbol(lang: store.lang)))", text: $prText)
                        .keyboardType(.decimalPad)
                }
                Section("Категория") {
                    Picker("Часть тела", selection: $category) {
                        ForEach(ExerciseCategory.allCases) { c in
                            Text(c.labelRu).tag(c)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: category) { _, newVal in
                        splitTag = newVal == .lower ? .legs : .push
                    }

                    if category == .upper {
                        Picker("День сплита", selection: $splitTag) {
                            Text("Жим (Грудь/Плечи)").tag(SplitTag.push)
                            Text("Тяга (Спина/Руки)").tag(SplitTag.pull)
                        }
                    }
                }
            }
            .navigationTitle("Новое упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        let raw = Double(prText.replacingOccurrences(of: ",", with: ".")) ?? 40
                        let kg = IronL10n.kgFromDisplay(raw, unit: store.weightUnit)
                        onAdd(name, category, splitTag, kg)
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

private struct ExerciseDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let store: IronStore
    let exercise: Exercise
    let history: [PrEntry]
    let onLogPr: (Double, Int) -> Void
    let onDelete: () -> Void

    @State private var weightText = ""
    @State private var repsText = "1"

    private var unit: WeightUnit { store.weightUnit }
    private var lang: AppLanguage { store.lang }

    private var est1Rm: Double {
        history.last?.estimated1RmKg ?? exercise.prWeightKg
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(exercise.category.labelRu.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(IronColors.lime)

                    if !history.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Chart(Array(history.suffix(12).enumerated()), id: \.element.id) { idx, entry in
                                let val = IronL10n.displayWeightValue(entry.weightKg, unit: unit)
                                AreaMark(
                                    x: .value("№", idx),
                                    y: .value(unit.symbol(lang: lang), val)
                                )
                                .foregroundStyle(IronColors.lime.opacity(0.18))

                                LineMark(
                                    x: .value("№", idx),
                                    y: .value(unit.symbol(lang: lang), val)
                                )
                                .foregroundStyle(IronColors.lime)
                                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))

                                PointMark(
                                    x: .value("№", idx),
                                    y: .value(unit.symbol(lang: lang), val)
                                )
                                .foregroundStyle(IronColors.lime)
                            }
                            .frame(height: 150)
                            .chartXAxis(.hidden)
                        }
                        .padding(14)
                        .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    HStack {
                        VStack(alignment: .leading) {
                            Text("РАСЧЁТНЫЙ 1ПМ")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IronColors.textSecondary)
                            Text(IronL10n.formatWeight(est1Rm, unit: unit, lang: lang))
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundStyle(IronColors.lime)
                        }
                        Spacer()
                        VStack(alignment: .leading) {
                            Text("РАБОЧИЙ ВЕС")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IronColors.textSecondary)
                            Text(IronL10n.formatWeight(exercise.currentWorkingWeightKg, unit: unit, lang: lang))
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundStyle(IronColors.textPrimary)
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach([70, 80, 85], id: \.self) { pct in
                            let w = AdaptiveEngine.roundToPlate(est1Rm * Double(pct) / 100.0)
                            IronPillBadge(text: "\(pct)%: \(IronL10n.formatWeight(w, unit: unit, lang: lang))")
                        }
                    }

                    Text("ЗАПИСАТЬ НОВЫЙ РЕКОРД")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(IronColors.textSecondary)

                    HStack(spacing: 8) {
                        TextField("Вес (\(unit.symbol(lang: lang)))", text: $weightText)
                            .keyboardType(.decimalPad)
                            .padding(12)
                            .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        TextField("Повт.", text: $repsText)
                            .keyboardType(.numberPad)
                            .frame(width: 70)
                            .padding(12)
                            .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button("Ок") {
                            let rawW = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 0
                            let kg = IronL10n.kgFromDisplay(rawW, unit: unit)
                            let r = Int(repsText) ?? 1
                            if kg > 0, r > 0 {
                                onLogPr(kg, r)
                                let nextKg = kg + IronL10n.weightStepKg(for: unit)
                                weightText = IronL10n.formatWeight(nextKg, unit: unit, lang: lang, includeUnit: false)
                            }
                        }
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(IronColors.limeButtonFg)
                        .padding(.horizontal, 18)
                        .frame(height: 46)
                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if !history.isEmpty {
                        Text("ИСТОРИЯ")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(IronColors.textSecondary)

                        ForEach(history.suffix(5).reversed()) { entry in
                            HStack {
                                Text(Date(timeIntervalSince1970: Double(entry.recordedAtEpochMs) / 1000).formatted(date: .abbreviated, time: .omitted))
                                    .font(.system(size: 13))
                                    .foregroundStyle(IronColors.textSecondary)
                                Spacer()
                                Text("\(IronL10n.formatWeight(entry.weightKg, unit: unit, lang: lang)) × \(entry.reps)")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(IronColors.bg)
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Удалить", role: .destructive, action: onDelete)
                        .foregroundStyle(IronColors.danger)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
            .onAppear {
                let nextKg = exercise.prWeightKg + IronL10n.weightStepKg(for: unit)
                weightText = IronL10n.formatWeight(nextKg, unit: unit, lang: lang, includeUnit: false)
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
    }
}
