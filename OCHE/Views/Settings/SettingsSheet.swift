import SwiftUI
import SwiftData

/// Bottom-sheet settings panel: feedback toggles bound to `SettingsStore`.
struct SettingsSheet: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var confirmErase = false
    @State private var erased = false
    @State private var backupFile: BackupFile? = nil
    @State private var exporting = false
    @State private var importing = false
    /// What the last backup or restore did.
    @State private var backupMessage: String? = nil

    var body: some View {
        ZStack {
            AmbientBackground()

            FitOrScroll { page }
        }
        // Kept outside FitOrScroll, which builds its content twice.
        .confirmationDialog(
            "Delete all stats and players?",
            isPresented: $confirmErase,
            titleVisibility: .visible
        ) {
            Button("Delete Everything", role: .destructive, action: eraseAllData)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Match history, player profiles, photos and saved input choices are removed from this iPhone. This cannot be undone.")
        }
        .fileExporter(isPresented: $exporting, document: backupFile, contentType: .json, defaultFilename: "OCHE backup") { result in
            if case .success = result { backupMessage = "Backup saved." }
            backupFile = nil
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { restoreBackup(from: url) }
        }
        .alert(backupMessage ?? "", isPresented: Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    /// Title, toggles, data controls and the about line.
    private var page: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("SETTINGS")
                    .font(OcheFont.heading(24))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolFont(24)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Close settings")
            }
            .padding(.top, 8)

            VStack(spacing: 0) {
                toggleRow("Sound Effects", icon: "speaker.wave.2.fill", isOn: $settings.soundEnabled)
                divider
                toggleRow("Voice Caller", icon: "mic.fill", isOn: $settings.callerEnabled)
                if settings.callerEnabled {
                    callerVolumeRow
                }
                divider
                toggleRow("Walk-on Music", icon: "music.note", isOn: $settings.walkOnEnabled)
                divider
                toggleRow("Haptics", icon: "iphone.radiowaves.left.and.right", isOn: $settings.hapticsEnabled)
                divider
                toggleRow("Confetti", icon: "sparkles", isOn: $settings.particlesEnabled)
                divider
                toggleRow("Score Popups", icon: "bubble.middle.top.fill", isOn: $settings.popupsEnabled)
                divider
                toggleRow("Screen Flash", icon: "bolt.fill", isOn: $settings.flashEnabled)
            }
            .cardStyle(cornerRadius: Corner.xl)

            HStack(spacing: 10) {
                backupButton("Back Up", icon: "square.and.arrow.up", action: makeBackup)
                backupButton("Restore", icon: "square.and.arrow.down") { importing = true }
            }

            // Everything lives only on this phone; this is the way to
            // remove it again without deleting the app.
            Button(role: .destructive) {
                confirmErase = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: erased ? "checkmark.circle.fill" : "trash")
                        .frame(width: 24)
                    Text(erased ? "All Data Deleted" : "Delete All Stats and Players")
                        .font(OcheFont.bodyBold(15))
                    Spacer()
                }
                .foregroundStyle(erased ? Theme.textSecondary : Theme.bust)
                .padding(16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .disabled(erased)
            .cardStyle(cornerRadius: Corner.xl)

            Spacer()

            VStack(spacing: 4) {
                Text("OCHE")
                    .font(OcheFont.heading(18))
                Text("No account. Your data stays on this iPhone.")
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 24)
        }
        .padding(20)
    }

    private func backupButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(OcheFont.bodyBold(15))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(SquashButtonStyle())
        .cardStyle(cornerRadius: Corner.xl)
    }

    private func makeBackup() {
        do {
            backupFile = BackupFile(data: try Backup.current(in: modelContext).encoded())
            exporting = true
        } catch {
            backupMessage = "The backup could not be made."
        }
    }

    private func restoreBackup(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let added = try Backup.decode(Data(contentsOf: url)).restore(into: modelContext)
            backupMessage = "Added \(added.matches) matches and \(added.players) players."
            erased = false
        } catch {
            backupMessage = "That file is not an OCHE backup."
        }
    }

    private func eraseAllData() {
        try? modelContext.delete(model: MatchRecord.self)
        try? modelContext.delete(model: PlayerProfile.self)
        try? modelContext.save()
        PlayerPreferences.removeAll()
        SetupMemory.removeAll()
        router.tournament = nil
        WalkOnStore.removeAll()
        SavedMatch.clear()
        PastSession.clearAll()
        Evening.clear()
        erased = true
    }

    /// Lets go of the slider to hear how loud the caller now is.
    private var callerVolumeRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 24)
            Slider(value: $settings.callerVolume, in: 0.1...1) { editing in
                if !editing { SpeechCaller.shared.callVisit(100) }
            }
            .tint(Theme.accent)
            .accessibilityLabel("Caller volume")
            Image(systemName: "speaker.wave.3.fill")
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var divider: some View {
        Divider().overlay(Theme.stroke)
    }

    private func toggleRow(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 24)
                Text(title)
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .tint(Theme.accent)
        .padding(16)
    }
}
