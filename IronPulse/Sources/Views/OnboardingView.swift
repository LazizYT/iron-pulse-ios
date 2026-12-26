import SwiftUI

struct OnboardingView: View {
    let store: IronStore

    @State private var name = ""
    @State private var weightText = "80"
    @State private var heightText = "178"
    @State private var goal: FitnessGoal = .bulk

    private var previewWeight: Double {
        min(160, max(45, Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 80))
    }

    private var previewTargets: MacroTargets {
        AdaptiveEngine.calculateBaseTargets(bodyWeightKg: previewWeight, goal: goal)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("PULSE")
                    .font(.system(size: 16, weight: .heavy))
                    .tracking(0.6)
                    .foregroundStyle(IronColors.lime)

                Text("Стань сильнее.")
                    .font(.system(size: 36, weight: .heavy))
                    .foregroundStyle(IronColors.textPrimary)

                Text("Настрой профиль под себя. Всё хранится локально на iPhone.")
                    .font(.system(size: 15))
                    .foregroundStyle(IronColors.textSecondary)

                IronCard {
                    VStack(alignment: .leading, spacing: 14) {
                        fieldLabel("ИМЯ")
                        TextField("Алекс", text: $name)
                            .padding(12)
                            .background(IronColors.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                fieldLabel("ВЕС ТЕЛА (КГ)")
                                TextField("80", text: $weightText)
                                    .keyboardType(.decimalPad)
                                    .padding(12)
                                    .background(IronColors.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                fieldLabel("РОСТ (СМ)")
                                TextField("178", text: $heightText)
                                    .keyboardType(.numberPad)
                                    .padding(12)
                                    .background(IronColors.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }

                        fieldLabel("ЦЕЛЬ")
                        HStack(spacing: 8) {
                            ForEach(FitnessGoal.allCases) { item in
                                IronFilterChip(
                                    title: IronL10n.goalLabel(item, store.lang),
                                    isSelected: goal == item
                                ) {
                                    goal = item
                                }
                            }
                        }
                    }
                }

                IronCard {
                    fieldLabel("РАСЧЁТНАЯ НОРМА")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(IronFormatters.spacedInt(previewTargets.calories))
                            .font(.system(size: 32, weight: .heavy))
                            .foregroundStyle(IronColors.lime)
                        Text("ккал / день")
                            .font(.system(size: 14))
                            .foregroundStyle(IronColors.textSecondary)
                    }
                    .padding(.top, 6)

                    Text("Б \(previewTargets.proteinG) г · Ж \(previewTargets.fatG) г · У \(previewTargets.carbsG) г")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(IronColors.textSecondary)
                        .padding(.top, 4)
                }

                Button {
                    let h = min(230, max(120, Double(heightText) ?? 178))
                    store.completeOnboarding(
                        name: name,
                        bodyWeightKg: previewWeight,
                        heightCm: h,
                        goal: goal
                    )
                } label: {
                    Text("Начать →")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(IronColors.limeButtonFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    store.loadDemoShowcase()
                } label: {
                    Text("Посмотреть демо-данные")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(IronColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(IronColors.bg.ignoresSafeArea())
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(IronColors.textSecondary)
    }
}
