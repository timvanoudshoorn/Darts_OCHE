import SwiftUI
import SwiftData

/// Bottom-sheet settings panel: feedback toggles bound to `SettingsStore`.
struct SettingsSheet: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var confirmErase = false
    @State private var erased = false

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
        .presentationDetents([.medium, .large])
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

    private func eraseAllData() {
        try? modelContext.delete(model: MatchRecord.self)
        try? modelContext.delete(model: PlayerProfile.self)
        try? modelContext.save()
        PlayerPreferences.removeAll()
        SetupMemory.removeAll()
        erased = true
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
