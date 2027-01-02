import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers
import UIKit

/// Creates or edits one player: name, colour and photo.
struct PlayerEditorView: View {
    let profile: PlayerProfile?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [PlayerProfile]

    @State private var name: String
    @State private var nickname: String
    @State private var colorHex: Int
    @State private var photo: Data?
    @State private var pickedItem: PhotosPickerItem? = nil
    /// A freshly picked photo waiting to be framed.
    @State private var cropping: CropItem? = nil
    @State private var inputMode: InputMode
    @State private var favouriteDoubles: [Int]
    @State private var walkOnFile: String?
    @State private var walkOnName: String?
    @State private var walkOnStart: Double
    @State private var pickingMusic = false
    @State private var musicFailed = false
    @State private var preview = WalkOnPlayer()
    @State private var confirmDelete = false

    private struct CropItem: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    init(profile: PlayerProfile?) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        _nickname = State(initialValue: profile?.nickname ?? "")
        let chosen = profile?.colorHex ?? 0
        let fallback = profile.map { PlayerPalette.automatic(for: $0.name) } ?? PlayerPalette.colors[0]
        _colorHex = State(initialValue: chosen != 0 ? chosen : fallback)
        _photo = State(initialValue: profile?.photoData)
        _favouriteDoubles = State(initialValue: profile?.favourites ?? [])
        _walkOnFile = State(initialValue: profile?.walkOnFile)
        _walkOnName = State(initialValue: profile?.walkOnName)
        _walkOnStart = State(initialValue: profile?.walkOnStart ?? 0)
        _inputMode = State(initialValue: profile.flatMap { PlayerPreferences.inputMode(for: $0.name) } ?? .perDart)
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
                VStack(spacing: 14) {
                    header

                    AvatarCircle(name: cleanName.isEmpty ? "?" : cleanName, colorHex: colorHex, photo: photo, size: 92)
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

                    TextField("Nickname (optional)", text: $nickname)
                        .font(OcheFont.heading(20))
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.lg)
                        .onChange(of: nickname) { value in
                            if value.count > 30 { nickname = String(value.prefix(30)) }
                        }

                    scoringChoice

                    doubleChoice

                    walkOnChoice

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
                   let image = Self.workingCopy(from: data) {
                    cropping = CropItem(image: image)
                }
                pickedItem = nil
            }
        }
        .fullScreenCover(item: $cropping) { item in
            PhotoCropView(
                image: item.image,
                onCancel: { cropping = nil },
                onDone: { photo = $0; cropping = nil }
            )
        }
        .fileImporter(isPresented: $pickingMusic, allowedContentTypes: [.audio, .mpeg4Movie]) { result in
            guard case .success(let url) = result else { return }
            do {
                let file = try WalkOnStore.importFile(url)
                discardNewMusic()
                walkOnFile = file
                walkOnName = url.deletingPathExtension().lastPathComponent
                walkOnStart = 0
            } catch {
                musicFailed = true
            }
        }
        .alert("That file cannot be played", isPresented: $musicFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Pick an MP3 or M4A file.")
        }
        .onDisappear { preview.stop() }
        .confirmationDialog("Delete this player?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Player", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their profile, photo and lifetime stats are removed. Past matches stay in the history.")
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") {
                discardNewMusic()
                dismiss()
            }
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

    /// How this player enters scores. Every game starts with this choice.
    private var scoringChoice: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SCORING")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)
            Picker("Scoring", selection: $inputMode) {
                ForEach(InputMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text(inputMode == .perDart
                 ? "Tap every dart you throw."
                 : "Type the total of your three darts.")
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Checkout suggestions lean towards these, when that costs nothing.
    private var doubleChoice: some View {
        HStack {
            Text("FAVOURITE DOUBLES")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
            Menu {
                ForEach(Array(1...20) + [25], id: \.self) { n in
                    Toggle(DoublesEngine.label(n), isOn: Binding(
                        get: { favouriteDoubles.contains(n) },
                        set: { on in
                            favouriteDoubles.removeAll { $0 == n }
                            if on { favouriteDoubles.append(n) }
                        }
                    ))
                }
            } label: {
                Text(favouriteDoubles.isEmpty
                     ? "None"
                     : favouriteDoubles.sorted().map(DoublesEngine.label).joined(separator: ", "))
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(minHeight: 44)
            }
            .menuActionDismissBehavior(.disabled)
        }
        .frame(minHeight: 44)
    }

    /// The song that plays when this player comes on.
    private var walkOnChoice: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("WALK-ON MUSIC (OPTIONAL)")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)

            HStack(spacing: 10) {
                Button { pickingMusic = true } label: {
                    Label(walkOnName ?? "Choose a song", systemImage: "music.note")
                        .font(OcheFont.bodyBold(15))
                        .lineLimit(1)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                if let walkOnFile {
                    Button { preview.play(walkOnFile, from: walkOnStart) } label: {
                        Image(systemName: "play.fill")
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Play")
                    Button { preview.stop() } label: {
                        Image(systemName: "stop.fill")
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Stop")
                    Button {
                        preview.stop()
                        discardNewMusic()
                        self.walkOnFile = nil
                        walkOnName = nil
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Remove music")
                }
            }
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, Spacing.md)
            .cardStyle(cornerRadius: Corner.lg)

            if walkOnFile != nil {
                Stepper(value: $walkOnStart, in: 0...600, step: 1) {
                    Text("Starts at \(Int(walkOnStart) / 60):\(String(format: "%02d", Int(walkOnStart) % 60))")
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Removes a file picked in this sheet that is not going to be kept.
    private func discardNewMusic() {
        if walkOnFile != profile?.walkOnFile { WalkOnStore.delete(walkOnFile) }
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
            profile.nickname = nickname.trimmingCharacters(in: .whitespaces)
            profile.colorHex = colorHex
            profile.photoData = photo
            profile.favouriteDouble = 0
            profile.favouriteDoubles = favouriteDoubles
            if profile.walkOnFile != walkOnFile { WalkOnStore.delete(profile.walkOnFile) }
            profile.walkOnFile = walkOnFile
            profile.walkOnName = walkOnName
            profile.walkOnStart = walkOnStart
        } else {
            let new = PlayerProfile(name: cleanName)
            new.nickname = nickname.trimmingCharacters(in: .whitespaces)
            new.colorHex = colorHex
            new.photoData = photo
            new.favouriteDoubles = favouriteDoubles
            new.walkOnFile = walkOnFile
            new.walkOnName = walkOnName
            new.walkOnStart = walkOnStart
            modelContext.insert(new)
        }
        PlayerPreferences.setInputMode(inputMode, for: cleanName)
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
        discardNewMusic()
        WalkOnStore.delete(profile.walkOnFile)
        modelContext.delete(profile)
        try? modelContext.save()
        dismiss()
    }

    /// The picked photo, scaled down so dragging and zooming stay smooth.
    private static func workingCopy(from data: Data) -> UIImage? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let longest = max(image.size.width, image.size.height)
        let limit: CGFloat = 2048
        guard longest > limit else { return image }
        let size = CGSize(width: image.size.width * limit / longest, height: image.size.height * limit / longest)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
