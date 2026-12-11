import MultiZaloCore
import SwiftUI

extension ProfileColor {
    var swiftUIColor: Color {
        switch self {
        case .zaloBlue: return Color(red: 0.0, green: 0.408, blue: 1.0)
        case .emerald: return Color(red: 0.063, green: 0.725, blue: 0.506)
        case .orange: return Color(red: 0.976, green: 0.451, blue: 0.086)
        case .purple: return Color(red: 0.545, green: 0.361, blue: 0.965)
        case .crimson: return Color(red: 0.937, green: 0.267, blue: 0.267)
        case .teal: return Color(red: 0.078, green: 0.722, blue: 0.651)
        case .indigo: return Color(red: 0.388, green: 0.400, blue: 0.945)
        case .pink: return Color(red: 0.925, green: 0.282, blue: 0.600)
        }
    }
}
