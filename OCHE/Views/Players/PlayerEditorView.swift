import SwiftUI
import SwiftData
import PhotosUI
import UIKit

/// Creates or edits one player: name, colour and photo.
struct PlayerEditorView: View {
    let profile: PlayerProfile?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [PlayerProfile]

    @State private var name: String
    @State private var colorHex: Int
    @State private var photo: Data?
    @State private var pickedItem: PhotosPickerItem? = nil
    @State private var confirmDelete = false

    init(profile: PlayerProfile?) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        let chosen = profile?.colorHex ?? 0
        let fallback = profile.map { PlayerPalette.automatic(for: $0.name) } ?? PlayerPalette.colors[0]
        _colorHex = State(initialValue: chosen != 0 ? chosen : fallback)
        _photo = State(initialValue: profile?.photoData)
    }

    private var cleanName: String { PlayerName.clean(name) }

    /// Why the name cannot be saved, if it cannot.
    private var nameProblem: String? {
        if cleanName.isEmpty { return nil }
        if PlayerName.isPlaceholder(cleanName) { return "That name is used for guests. Pick another one." }
        if let other = profiles.profile(named: cleanName), other.id != profile?.id {
            return "There is already a player called \(other.name)."
        }
        return nil
    }

    private var canSave: Bool { !cleanName.isEmpty && nameProblem == nil }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: 20) {
                    header

                    AvatarCircle(name: cleanName.isEmpty ? "?" : cleanName, colorHex: colorHex, photo: photo, size: 116)
                        .accessibilityHidden(true)

                    photoButtons

                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Name", text: $name)
                            .font(OcheFont.heading(22))
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .foregroundStyle(Theme.textPrimary)
                            .padding(Spacing.lg)
                            .cardStyle(cornerRadius: Corner.lg)
                            .onChange(of: name) { value in
                                if value.count > PlayerName.maxLength {
                                    name = String(value.prefix(PlayerName.maxLength))
                                }
                            }
                        if let nameProblem {
                            Text(nameProblem)
                                .font(OcheFont.body(13))
                                .foregroundStyle(Theme.bust)
                        }
                    }

                    colorGrid

                    if profile != nil {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete Player", systemImage: "trash")
                                .font(OcheFont.bodyBold(15))
                                .foregroundStyle(Theme.bust)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
                .padding(Spacing.xl)
            }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: pickedItem) { item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self),
                   let small = Self.thumbnail(from: data) {
                    photo = small
                }
                pickedItem = nil
            }
        }
        .confirmationDialog("Delete this player?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Player", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their profile, photo and lifetime stats are removed. Past matches stay in the history.")
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
                .font(OcheFont.bodyBold(16))
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
            Spacer()
            Text(profile == nil ? "New Player" : "Edit Player")
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Save", action: save)
                .font(OcheFont.heading(18))
                .foregroundStyle(canSave ? Theme.accent : Theme.textTertiary)
                .frame(minHeight: 44)
                .disabled(!canSave)
        }
    }

    private var photoButtons: some View {
        HStack(spacing: 10) {
            PhotosPicker(selection: $pickedItem, matching: .images) {
                Label(photo == nil ? "Choose Photo" : "Change Photo", systemImage: "photo")
                    .font(OcheFont.bodyBold(15))
                    .padding(.horizontal, Spacing.lg)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Theme.surfaceElevated))
                    .foregroundStyle(Theme.textPrimary)
            }
            if photo != nil {
                Button("Remove") { photo = nil }
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
            }
        }
    }

    private var colorGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("COLOUR")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                ForEach(Array(PlayerPalette.colors.enumerated()), id: \.element) { index, hex in
                    Button { colorHex = hex } label: {
                        Circle()
                            .fill(PlayerPalette.color(hex))
                            .frame(width: 40, height: 40)
                            .overlay {
                                if hex == colorHex {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 17, weight: .heavy))
                                        .foregroundStyle(Theme.onAccent)
                                }
                            }
                            .frame(width: 48, height: 48)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .accessibilityLabel("Colour \(index + 1)")
                    .accessibilityAddTraits(hex == colorHex ? .isSelected : [])
                }
            }
            .padding(Spacing.md)
            .cardStyle(cornerRadius: Corner.lg)
        }
    }

    private func save() {
        guard canSave else { return }
        if let profile {
            let oldName = profile.name
            if oldName != cleanName { rename(from: oldName, to: cleanName) }
            profile.name = cleanName
            profile.colorHex = colorHex
            profile.photoData = photo
        } else {
            let new = PlayerProfile(name: cleanName)
            new.colorHex = colorHex
            new.photoData = photo
            modelContext.insert(new)
        }
        try? modelContext.save()
        dismiss()
    }

    /// Matches and saved choices refer to players by name, so a rename has to
    /// reach them too or the history would no longer belong to anyone.
    private func rename(from oldName: String, to newName: String) {
        let oldKey = PlayerName.key(oldName)
        let matches = (try? modelContext.fetch(FetchDescriptor<MatchRecord>())) ?? []
        for match in matches where match.playerNames.contains(where: { PlayerName.key($0) == oldKey }) {
            match.playerNames = match.playerNames.map { PlayerName.key($0) == oldKey ? newName : $0 }
        }
        PlayerPreferences.rename(from: oldName, to: newName)
        SetupMemory.rename(from: oldName, to: newName)
    }

    private func delete() {
        guard let profile else { return }
        modelContext.delete(profile)
        try? modelContext.save()
        dismiss()
    }

    /// A 320 px square from the middle of the picked photo: sharp enough for
    /// every avatar and small enough to store with the profile.
    private static func thumbnail(from data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let side: CGFloat = 320
        let scale = side / min(image.size.width, image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).jpegData(withCompressionQuality: 0.85) { _ in
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        }
    }
}
