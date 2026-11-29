import SwiftUI

/// Selectable Liquid Glass ambient backdrop presets with tuned Light (Daylight Frost)
/// and Dark (Midnight Frost) palettes matching Android v3.5.
public enum GlassPreset: String, CaseIterable, Identifiable, Codable {
    case `default` = "default"
    case emerald = "emerald"
    case neon = "neon"
    case sunset = "sunset"
    case monochrome = "monochrome"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .default: return "Стандарт"
        case .emerald: return "Изумруд"
        case .neon: return "Неон"
        case .sunset: return "Закат"
        case .monochrome: return "Монохром"
        }
    }

    public struct Palette: Equatable {
        public let base: Color
        public let blob1: Color
        public let blob2: Color
        public let blob3: Color
        public let warm: Color
        public let accent: Color

        public init(
            base: Color,
            blob1: Color,
            blob2: Color,
            blob3: Color,
            warm: Color,
            accent: Color
        ) {
            self.base = base
            self.blob1 = blob1
            self.blob2 = blob2
            self.blob3 = blob3
            self.warm = warm
            self.accent = accent
        }
    }

    public var lightPalette: Palette {
        switch self {
        case .default:
            return Palette(
                base: Color(hex: "#EEF3FA"),
                blob1: Color(hex: "#D4E5FC"),
                blob2: Color(hex: "#E5DCF9"),
                blob3: Color(hex: "#C9EEF2"),
                warm: Color(hex: "#F7E4D0"),
                accent: Color(hex: "#2B50D8")
            )
        case .emerald:
            return Palette(
                base: Color(hex: "#EDF6F3"),
                blob1: Color(hex: "#C8EFE1"),
                blob2: Color(hex: "#D4EAF7"),
                blob3: Color(hex: "#DBF2D7"),
                warm: Color(hex: "#F3E8CE"),
                accent: Color(hex: "#047857")
            )
        case .neon:
            return Palette(
                base: Color(hex: "#F3EFFB"),
                blob1: Color(hex: "#DDD4FE"),
                blob2: Color(hex: "#F6CFFB"),
                blob3: Color(hex: "#C6E8FB"),
                warm: Color(hex: "#FDE0D0"),
                accent: Color(hex: "#6D28D9")
            )
        case .sunset:
            return Palette(
                base: Color(hex: "#FAF2EE"),
                blob1: Color(hex: "#FDE0CC"),
                blob2: Color(hex: "#F8D6E6"),
                blob3: Color(hex: "#FBEDC6"),
                warm: Color(hex: "#F6CEB4"),
                accent: Color(hex: "#C2410C")
            )
        case .monochrome:
            return Palette(
                base: Color(hex: "#F1F3F6"),
                blob1: Color(hex: "#E1E5EC"),
                blob2: Color(hex: "#E9ECF2"),
                blob3: Color(hex: "#D8DEE7"),
                warm: Color(hex: "#E8E4DE"),
                accent: Color(hex: "#334155")
            )
        }
    }

    public var darkPalette: Palette {
        switch self {
        case .default:
            return Palette(
                base: Color(hex: "#0A0F1C"),
                blob1: Color(hex: "#1D2C5C"),
                blob2: Color(hex: "#2B1B4F"),
                blob3: Color(hex: "#0F3B4D"),
                warm: Color(hex: "#3F2519"),
                accent: Color(hex: "#6C8CFF")
            )
        case .emerald:
            return Palette(
                base: Color(hex: "#071614"),
                blob1: Color(hex: "#0E3E36"),
                blob2: Color(hex: "#123349"),
                blob3: Color(hex: "#1B4530"),
                warm: Color(hex: "#3A2D18"),
                accent: Color(hex: "#34D399")
            )
        case .neon:
            return Palette(
                base: Color(hex: "#0D081B"),
                blob1: Color(hex: "#381970"),
                blob2: Color(hex: "#561760"),
                blob3: Color(hex: "#0E3E69"),
                warm: Color(hex: "#4F1D3E"),
                accent: Color(hex: "#A855F7")
            )
        case .sunset:
            return Palette(
                base: Color(hex: "#170D12"),
                blob1: Color(hex: "#592423"),
                blob2: Color(hex: "#4A1A3C"),
                blob3: Color(hex: "#543216"),
                warm: Color(hex: "#662D1A"),
                accent: Color(hex: "#FB923C")
            )
        case .monochrome:
            return Palette(
                base: Color(hex: "#0C0E13"),
                blob1: Color(hex: "#222733"),
                blob2: Color(hex: "#1A1F29"),
                blob3: Color(hex: "#2B313E"),
                warm: Color(hex: "#33302C"),
                accent: Color(hex: "#94A3B8")
            )
        }
    }

    public var swatchStart: Color {
        switch self {
        case .default: return Color(hex: "#3B6EF5")
        case .emerald: return Color(hex: "#059669")
        case .neon: return Color(hex: "#7C3AED")
        case .sunset: return Color(hex: "#EA580C")
        case .monochrome: return Color(hex: "#475569")
        }
    }

    public var swatchEnd: Color {
        switch self {
        case .default: return Color(hex: "#7C5CFA")
        case .emerald: return Color(hex: "#34D399")
        case .neon: return Color(hex: "#EC4899")
        case .sunset: return Color(hex: "#F472B6")
        case .monochrome: return Color(hex: "#94A3B8")
        }
    }

    public func palette(for colorScheme: ColorScheme) -> Palette {
        colorScheme == .dark ? darkPalette : lightPalette
    }

    public func accentColor(for colorScheme: ColorScheme?) -> Color {
        let isDark = (colorScheme == .dark)
        return isDark ? darkPalette.accent : lightPalette.accent
    }

    public static func fromId(_ id: String?) -> GlassPreset {
        guard let raw = id?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty else {
            return .default
        }
        return GlassPreset(rawValue: raw) ?? .default
    }
}
