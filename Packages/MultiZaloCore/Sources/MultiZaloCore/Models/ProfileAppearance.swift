import Foundation

/// Preset color palette for distinguishing multiple Zalo profiles.
public enum ProfileColor: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case zaloBlue
    case emerald
    case orange
    case purple
    case crimson
    case teal
    case indigo
    case pink

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .zaloBlue: return "Xanh Zalo"
        case .emerald: return "Xanh lá"
        case .orange: return "Cam"
        case .purple: return "Tím"
        case .crimson: return "Đỏ"
        case .teal: return "Xanh ngọc"
        case .indigo: return "Chàm"
        case .pink: return "Hồng"
        }
    }

    /// Hex RGB string for UI rendering without coupling Core to SwiftUI Color.
    public var hexRGB: String {
        switch self {
        case .zaloBlue: return "#0068FF"
        case .emerald: return "#10B981"
        case .orange: return "#F97316"
        case .purple: return "#8B5CF6"
        case .crimson: return "#EF4444"
        case .teal: return "#14B8A6"
        case .indigo: return "#6366F1"
        case .pink: return "#EC4899"
        }
    }
}

/// Curated SF Symbol names for profile badges.
public enum ProfileIcon: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case person = "person.fill"
    case briefcase = "briefcase.fill"
    case house = "house.fill"
    case storefront = "storefront.fill"
    case star = "star.fill"
    case heart = "heart.fill"
    case bolt = "bolt.fill"
    case message = "message.fill"

    public var id: String { rawValue }

    public var symbolName: String { rawValue }
}
