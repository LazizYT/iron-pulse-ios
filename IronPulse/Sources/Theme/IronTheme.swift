import SwiftUI
import UIKit

enum IronColors {
    private static func dynamic(dark: UInt32, light: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .light ? light : dark
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
    }

    static let bg = dynamic(dark: 0x0A0B0D, light: 0xF4F5F7)
    static let surface = dynamic(dark: 0x14171C, light: 0xFFFFFF)
    static let surfaceElevated = dynamic(dark: 0x1D2129, light: 0xEAECEF)
    static let lime = dynamic(dark: 0xC7E82D, light: 0x5B8200)
    static let limeBg = dynamic(dark: 0x232B13, light: 0xE7F3C2)
    static let limeButtonBg = Color(red: 0xC7 / 255.0, green: 0xE8 / 255.0, blue: 0x2D / 255.0)
    static let limeButtonFg = Color(red: 0x0A / 255.0, green: 0x0B / 255.0, blue: 0x0D / 255.0)
    static let amber = dynamic(dark: 0xE5A032, light: 0xB86E00)
    static let amberBg = dynamic(dark: 0x2D2312, light: 0xFDF0D5)
    static let blue = dynamic(dark: 0x4AA8F0, light: 0x1A73C7)
    static let blueBg = dynamic(dark: 0x142636, light: 0xDCEEFF)
    static let divider = dynamic(dark: 0x262B35, light: 0xDCE0E6)
    static let textPrimary = dynamic(dark: 0xFFFFFF, light: 0x111318)
    static let textSecondary = dynamic(dark: 0x8B93A0, light: 0x5A6270)
    static let textMuted = dynamic(dark: 0x5D6572, light: 0x8A92A0)
    static let danger = dynamic(dark: 0xE05A5A, light: 0xD13B3B)

    static let trackPalette: [Color] = [
        Color(red: 0xC7 / 255.0, green: 0xE8 / 255.0, blue: 0x2D / 255.0),
        Color(red: 0xF4 / 255.0, green: 0x87 / 255.0, blue: 0x42 / 255.0),
        Color(red: 0x5B / 255.0, green: 0xAE / 255.0, blue: 0xE8 / 255.0),
        Color(red: 0x93 / 255.0, green: 0x73 / 255.0, blue: 0xC7 / 255.0),
        Color(red: 0xD9 / 255.0, green: 0x5B / 255.0, blue: 0x5B / 255.0),
    ]

    static let trackUIColorPalette: [UIColor] = [
        UIColor(red: 0xC7 / 255.0, green: 0xE8 / 255.0, blue: 0x2D / 255.0, alpha: 1),
        UIColor(red: 0xF4 / 255.0, green: 0x87 / 255.0, blue: 0x42 / 255.0, alpha: 1),
        UIColor(red: 0x5B / 255.0, green: 0xAE / 255.0, blue: 0xE8 / 255.0, alpha: 1),
        UIColor(red: 0x93 / 255.0, green: 0x73 / 255.0, blue: 0xC7 / 255.0, alpha: 1),
        UIColor(red: 0xD9 / 255.0, green: 0x5B / 255.0, blue: 0x5B / 255.0, alpha: 1),
    ]
}

struct IronCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(padding)
        .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(IronColors.divider.opacity(0.75), lineWidth: 1)
        )
    }
}

struct IronPillBadge: View {
    let text: String
    var textColor: Color = IronColors.lime
    var bgColor: Color = IronColors.limeBg

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .tracking(0.4)
            .foregroundStyle(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(bgColor, in: Capsule())
    }
}

struct IronFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? IronColors.lime : IronColors.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    isSelected ? IronColors.limeBg : IronColors.surfaceElevated,
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(
                        isSelected ? IronColors.lime.opacity(0.4) : Color.clear,
                        lineWidth: 1
                    )
                )
        }
        .buttonStyle(.plain)
    }
}

struct IronBrandHeader: View {
    let subtitle: String
    let title: String
    var actionLabel: String? = nil
    var actionSymbol: String? = nil
    var onAction: (() -> Void)? = nil
    var onSettings: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("PULSE")
                    .font(.system(size: 15, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(IronColors.lime)

                Spacer()

                if let actionLabel, let actionSymbol, let onAction {
                    Button(action: onAction) {
                        Label(actionLabel, systemImage: actionSymbol)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(IronColors.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(IronColors.surfaceElevated, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if let onSettings {
                    Button(action: onSettings) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(IronColors.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(IronColors.surfaceElevated, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(subtitle.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(IronColors.textSecondary)

            Text(title)
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(IronColors.textPrimary)
        }
    }
}

enum IronFormatters {
    static func spacedInt(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func durationMmSs(_ totalSeconds: Int) -> String {
        let safe = max(0, totalSeconds)
        return String(format: "%02d:%02d", safe / 60, safe % 60)
    }

    static func currentEpochDay(for date: Date = Date()) -> Int {
        let start = Calendar.current.startOfDay(for: date)
        return Int(floor(start.timeIntervalSince1970 / 86_400.0))
    }

    static func dateFromEpochDay(_ epochDay: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(epochDay) * 86_400.0)
    }

    /// 0 = Monday ... 6 = Sunday
    static func mondayBasedWeekdayIndex(for date: Date = Date()) -> Int {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 = Sun, 2 = Mon
        return (weekday + 5) % 7
    }
}
