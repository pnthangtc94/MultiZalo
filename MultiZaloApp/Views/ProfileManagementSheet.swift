import MultiZaloCore
import SwiftUI

/// Form for creating a new Zalo profile or editing an existing one.
struct ProfileEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    @State private var name: String
    @State private var selectedColor: ProfileColor
    @State private var selectedIcon: ProfileIcon
    let onSave: (String, ProfileColor, ProfileIcon) -> Void

    init(
        title: String,
        initialName: String = "",
        initialColor: ProfileColor = .zaloBlue,
        initialIcon: ProfileIcon = .person,
        onSave: @escaping (String, ProfileColor, ProfileIcon) -> Void
    ) {
        self.title = title
        _name = State(initialValue: initialName)
        _selectedColor = State(initialValue: initialColor)
        _selectedIcon = State(initialValue: initialIcon)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin tài khoản") {
                    TextField("Tên gợi nhớ (VD: Cá nhân, Công việc, Shop...)", text: $name)
                        .textInputAutocapitalization(.words)
                }

                Section("Màu nhận diện") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(ProfileColor.allCases) { color in
                            Button {
                                selectedColor = color
                            } label: {
                                VStack(spacing: 4) {
                                    Circle()
                                        .fill(color.swiftUIColor)
                                        .frame(width: 34, height: 34)
                                        .overlay {
                                            if selectedColor == color {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.bold())
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                    Text(color.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Biểu tượng") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(ProfileIcon.allCases) { icon in
                            let isSelected = selectedIcon == icon
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon.symbolName)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(isSelected ? .white : selectedColor.swiftUIColor)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(isSelected ? selectedColor.swiftUIColor : Color(.secondarySystemBackground))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        onSave(name, selectedColor, selectedIcon)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

/// Sheet listing all Zalo profiles with add, edit, and confirmed delete actions.
struct ProfileManagementSheet: View {
    @Environment(\.dismiss) private var dismiss

    let profileStore: ProfileStore
    @State private var isShowingAddEditor = false
    @State private var editingProfile: ZaloProfile?
    @State private var profilePendingDeletion: ZaloProfile?
    @State private var isDeleting = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(profileStore.profiles) { profile in
                        HStack(spacing: 12) {
                            Image(systemName: profile.icon.symbolName)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(profile.color.swiftUIColor, in: RoundedRectangle(cornerRadius: 10))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.sanitizedName)
                                    .font(.headline)
                                if profile.id == profileStore.activeProfileID {
                                    Text("Đang mở")
                                        .font(.caption)
                                        .foregroundStyle(profile.color.swiftUIColor)
                                }
                            }

                            Spacer()

                            Button {
                                editingProfile = profile
                            } label: {
                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            profileStore.selectProfile(id: profile.id)
                            dismiss()
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                profilePendingDeletion = profile
                            } label: {
                                Label("Xóa", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("Danh sách tài khoản (\(profileStore.profiles.count))")
                } footer: {
                    Text("Mỗi tài khoản được cô lập hoàn toàn trong một kho dữ liệu WebKit riêng biệt. Xóa tài khoản sẽ dọn sạch toàn bộ cookie và phiên đăng nhập của tài khoản đó.")
                }
            }
            .navigationTitle("Quản lý tài khoản")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isShowingAddEditor = true
                    } label: {
                        Label("Thêm", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isShowingAddEditor) {
                ProfileEditorView(title: "Thêm tài khoản Zalo") { name, color, icon in
                    _ = try? profileStore.addProfile(name: name, color: color, icon: icon)
                }
            }
            .sheet(item: $editingProfile) { profile in
                ProfileEditorView(
                    title: "Sửa tài khoản",
                    initialName: profile.name,
                    initialColor: profile.color,
                    initialIcon: profile.icon
                ) { name, color, icon in
                    try? profileStore.updateProfile(id: profile.id, name: name, color: color, icon: icon)
                }
            }
            .confirmationDialog(
                "Xóa tài khoản \"\(profilePendingDeletion?.sanitizedName ?? "")\"?",
                isPresented: Binding(
                    get: { profilePendingDeletion != nil },
                    set: { if !$0 { profilePendingDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Xóa tài khoản & dọn sạch phiên", role: .destructive) {
                    guard let target = profilePendingDeletion else { return }
                    profilePendingDeletion = nil
                    isDeleting = true
                    Task {
                        try? await profileStore.deleteProfile(id: target.id)
                        isDeleting = false
                    }
                }
                Button("Hủy", role: .cancel) {
                    profilePendingDeletion = nil
                }
            } message: {
                Text("Toàn bộ cookie và phiên đăng nhập Zalo của tài khoản này sẽ bị xóa vĩnh viễn. Các tài khoản khác không bị ảnh hưởng.")
            }
            .disabled(isDeleting)
        }
    }
}
