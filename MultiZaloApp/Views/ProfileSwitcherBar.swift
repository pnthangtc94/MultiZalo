import MultiZaloCore
import SwiftUI

/// Bottom one-handed account switcher bar optimized for iPhone ergonomics.
struct ProfileSwitcherBar: View {
    let profiles: [ZaloProfile]
    let activeProfileID: UUID?
    let onSelect: (UUID) -> Void
    let onManageProfiles: () -> Void
    let onAddProfile: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(profiles) { profile in
                        let isSelected = profile.id == activeProfileID
                        Button {
                            onSelect(profile.id)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: profile.icon.symbolName)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(isSelected ? .white : profile.color.swiftUIColor)

                                Text(profile.sanitizedName)
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .white : .primary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? profile.color.swiftUIColor : Color(.secondarySystemBackground))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isSelected ? Color.clear : profile.color.swiftUIColor.opacity(0.35),
                                        lineWidth: 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Tài khoản \(profile.sanitizedName)")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
            }

            Divider()
                .frame(height: 24)

            HStack(spacing: 6) {
                Button(action: onAddProfile) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                }
                .accessibilityLabel("Thêm tài khoản Zalo")

                Button(action: onManageProfiles) {
                    Image(systemName: "person.2.badge.gearshape")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(6)
                        .background(Color(.secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel("Quản lý danh sách tài khoản")
            }
            .padding(.trailing, 12)
        }
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) {
            Divider()
        }
    }
}
