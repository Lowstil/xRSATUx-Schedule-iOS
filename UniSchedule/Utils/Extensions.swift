import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    // Adaptive theme colors
    static let uniCardBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.12, green: 0.13, blue: 0.15, alpha: 1.0)
            : UIColor.systemBackground
    })
    
    static let uniCardBorder = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.25, alpha: 0.5)
            : UIColor(white: 0.88, alpha: 0.8)
    })
    
    static let uniTodayBadge = Color.blue
    static let uniTomorrowBadge = Color.orange
    static let uniFutureBadge = Color.purple
    
    // Impeccable Liquid Glass accent & semantic tokens (Daylight Frost Light / Midnight Frost Dark)
    static let uniLiveEmerald = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1.0) // #34D399
            : UIColor(red: 0.016, green: 0.471, blue: 0.341, alpha: 1.0) // #047857
    })
    static let uniLiveDarkInk = Color(hex: "#0B1220")
    static let uniNextSky = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.424, green: 0.549, blue: 1.000, alpha: 1.0) // #6C8CFF
            : UIColor(red: 0.169, green: 0.314, blue: 0.847, alpha: 1.0) // #2B50D8
    })
    static let uniWindowAmber = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.984, green: 0.749, blue: 0.141, alpha: 1.0) // #FBBF24
            : UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0) // #B45309
    })
    static let uniAmber = uniWindowAmber
    static let uniPurple = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.655, green: 0.545, blue: 0.980, alpha: 1.0) // #A78BFA
            : UIColor(red: 0.427, green: 0.157, blue: 0.851, alpha: 1.0) // #6D28D9
    })
    static let uniCustomPurple = uniPurple
    static let uniRose = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1.0) // #F87171
            : UIColor(red: 0.784, green: 0.118, blue: 0.118, alpha: 1.0) // #C81E1E
    })
    static let uniTextPrimary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.957, green: 0.969, blue: 0.992, alpha: 1.0) // #F4F7FD
            : UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0) // #0F172A
    })
    static let uniTextSecondary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.631, green: 0.682, blue: 0.784, alpha: 1.0) // #A1AEC8
            : UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1.0) // #475569
    })

    // Adaptive Liquid Glass surface & stroke tokens (Daylight Frost / Midnight Frost)
    static let uniGlassSurface = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.086, green: 0.118, blue: 0.188, alpha: 0.62) // #9E161E30
            : UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 0.85) // #D9FFFFFF
    })

    static let uniGlassSurfaceStrong = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.106, green: 0.145, blue: 0.231, alpha: 0.82) // #D11B253B
            : UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 0.93) // #EDFFFFFF
    })

    static let uniGlassSurfaceFallback = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.086, green: 0.118, blue: 0.188, alpha: 0.94) // #F0161E30
            : UIColor(red: 0.980, green: 0.988, blue: 1.000, alpha: 0.98) // #FAFFFFFF
    })

    static let uniGlassCapsule = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.122, green: 0.161, blue: 0.251, alpha: 0.73) // #BA1F2940
            : UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 0.90) // #E5FFFFFF
    })

    static let uniGlassStrokeStart = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.35) // #59FFFFFF
            : UIColor(white: 1.0, alpha: 0.92) // #EBFFFFFF
    })

    static let uniGlassStrokeMid = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.10) // #18FFFFFF
            : UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 0.32) // #52CBD5E1
    })

    static let uniGlassStrokeEnd = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.18) // #2EFFFFFF
            : UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 0.38) // #6194A3B8
    })

    // Adaptive Liquid Glass backdrop tokens (fallback when preset is Default)
    static let uniBackdropBase = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.039, green: 0.059, blue: 0.110, alpha: 1.0) // #0A0F1C
            : UIColor(red: 0.933, green: 0.953, blue: 0.980, alpha: 1.0) // #EEF3FA
    })

    static let uniBackdropBlob1 = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.114, green: 0.173, blue: 0.361, alpha: 0.75) // #1D2C5C
            : UIColor(red: 0.831, green: 0.898, blue: 0.988, alpha: 0.85) // #D4E5FC
    })

    static let uniBackdropBlob2 = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.169, green: 0.106, blue: 0.310, alpha: 0.72) // #2B1B4F
            : UIColor(red: 0.898, green: 0.863, blue: 0.976, alpha: 0.80) // #E5DCF9
    })

    static let uniBackdropBlob3 = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.059, green: 0.231, blue: 0.302, alpha: 0.68) // #0F3B4D
            : UIColor(red: 0.788, green: 0.933, blue: 0.949, alpha: 0.78) // #C9EEF2
    })

    static let uniBackdropBlobWarm = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.247, green: 0.145, blue: 0.098, alpha: 0.72) // #3F2519
            : UIColor(red: 0.969, green: 0.894, blue: 0.816, alpha: 0.75) // #F7E4D0
    })

    // Lesson types colors
    static let typeLecture = Color.uniNextSky
    static let typePractice = Color.uniLiveEmerald
    static let typeLab = Color.uniWindowAmber
    static let typeOnline = Color.teal
    static let typeExam = Color.uniRose

    static func lessonTypeColor(for type: String) -> Color {
        UniSchedule.lessonTypeColor(for: type)
    }
}

public func lessonTypeColor(for type: String) -> Color {
    switch type {
    case Constants.lessonTypeLecture, Constants.lessonTypeOnlineLecture:
        return .uniNextSky
    case Constants.lessonTypePractice, Constants.lessonTypeOnlinePractice:
        return .uniLiveEmerald
    case Constants.lessonTypeLab:
        return .uniWindowAmber
    case Constants.lessonTypeExam:
        return .uniRose
    default:
        return .uniTextSecondary
    }
}

extension View {
    func cardStyle(isActive: Bool = false) -> some View {
        self
            .background(Color.uniCardBackground)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isActive ? Color.accentColor : Color.uniCardBorder, lineWidth: isActive ? 2 : 1)
            )
            .shadow(color: Color.black.opacity(isActive ? 0.12 : 0.04), radius: isActive ? 8 : 4, x: 0, y: isActive ? 4 : 2)
    }
}
