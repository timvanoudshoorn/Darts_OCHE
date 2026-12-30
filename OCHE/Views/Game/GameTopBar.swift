import SwiftUI
import SwiftData

/// Shared top bar for every game screen: quit, mode title, multi-step undo,
/// and settings — all within easy thumb reach since they sit at the top but
/// are large tap targets.
struct GameTopBar: View {
    var title: String
    /// Small line under the title, e.g. "DOUBLE OUT" or whose turn it is.
    var subtitle: String? = nil
    var accent: Color
    var canUndo: Bool
    var onUndo: () -> Void
    var onSettings: () -> Void
    var onQuit: () -> Void
    /// Whether the match can be saved and finished later.
    var resumable: Bool = true
    /// Modes with typed totals pass these, so the foldout can offer the
    /// current player's scoring input. `nil` hides that section.
    var inputMode: Binding<InputMode>? = nil
    var inputPlayer: String = ""
    var inputLocked: Bool = false
    /// 301/501 can show every visit so far. `nil` hides the entry.
    var onScorecard: (() -> Void)? = nil

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.modelContext) private var modelContext
    @State private var confirmQuit = false
    @State private var showMenu = false

    var body: some View {
        HStack(spacing: 8) {
            Button { confirmQuit = true } label: {
                Image(systemName: "xmark")
                    .symbolFont(16, weight: .bold)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1.5))
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityLabel("Quit match")
            // Never leave a match on a single tap.
            .confirmationDialog("Quit this match?", isPresented: $confirmQuit, titleVisibility: .visible) {
                if resumable {
                    Button("Save for Later", action: onQuit)
                    Button("Delete Match", role: .destructive) {
                        if let saved = SavedMatch.load(), saved.id == SavedMatch.activeID {
                            Evening.keepLegs(of: saved, in: modelContext)
                        }
                        SavedMatch.discardActive()
                        onQuit()
                    }
                } else {
                    Button("Quit Match", role: .destructive, action: onQuit)
                }
                Button("Keep Playing", role: .cancel) {}
            } message: {
                Text(resumable ? "A saved match can be finished from the home screen." : "Progress in this match will be lost.")
            }

            // Same width as the two buttons on the right, so the title sits
            // in the true middle.
            Color.clear.frame(width: 44, height: 44)

            VStack(spacing: 0) {
                Text(title.uppercased())
                    .font(OcheFont.scoreDisplay(22))
                    .tracking(1)
                    .foregroundStyle(LinearGradient(colors: [accent, accent.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: accent.opacity(0.35), radius: 8)
                    .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let subtitle {
                    Text(subtitle.uppercased())
                        .font(OcheFont.label(11))
                        .tracking(0.8)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 6)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Button(action: onUndo) {
                Image(systemName: "arrow.uturn.backward")
                    .symbolFont(16, weight: .bold)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1.5))
                    .foregroundStyle(canUndo ? Theme.textPrimary : Theme.textTertiary)
            }
            .disabled(!canUndo)
            .accessibilityLabel("Undo last dart")

            // Small foldout instead of a full sheet: quick switches here,
            // everything else behind "All Settings".
            Button {
                withAnimation(Motion.settle) { showMenu.toggle() }
            } label: {
                Image(systemName: "gearshape.fill")
                    .symbolFont(16, weight: .bold)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(showMenu ? accent.opacity(0.18) : Theme.surface))
                    .overlay(Circle().strokeBorder(showMenu ? accent : Theme.stroke, lineWidth: 1.5))
                    .foregroundStyle(showMenu ? accent : Theme.textSecondary)
            }
            .accessibilityLabel("Settings and scoring input")
            .accessibilityValue(showMenu ? "Expanded" : "Collapsed")
        }
        .overlay(alignment: .topTrailing) {
            if showMenu { menuPanel.offset(y: 54).transition(.scale(scale: 0.92, anchor: .topTrailing).combined(with: .opacity)) }
        }
        .zIndex(10)
        .buttonStyle(SquashButtonStyle())
    }

    // MARK: Foldout panel (game-styled, replaces the system menu)

    private var menuPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let inputMode {
                VStack(alignment: .leading, spacing: 8) {
                    Text("SCORING INPUT · \(inputPlayer.uppercased())")
                        .font(OcheFont.label(11))
                        .foregroundStyle(Theme.textTertiary)
                    HStack(spacing: 6) {
                        ForEach(InputMode.allCases, id: \.self) { choice in
                            let on = inputMode.wrappedValue == choice
                            Button { inputMode.wrappedValue = choice } label: {
                                Text(choice.title)
                                    .font(OcheFont.bodyBold(13))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: Corner.md).fill(on ? accent.opacity(0.2) : Theme.surfaceElevated))
                                    .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(on ? accent : Color.clear, lineWidth: 1.5))
                                    .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                            }
                            .disabled(inputLocked)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .opacity(inputLocked ? 0.5 : 1)
                    if inputLocked {
                        Text("Finish this turn's darts to switch")
                            .font(OcheFont.body(12))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                Divider().overlay(Theme.stroke)
            }

            VStack(spacing: 2) {
                panelToggle("Sound Effects", "speaker.wave.2.fill", $settings.soundEnabled)
                panelToggle("Voice Caller", "mic.fill", $settings.callerEnabled)
                panelToggle("Haptics", "iphone.radiowaves.left.and.right", $settings.hapticsEnabled)
                panelToggle("Score Popups", "sparkles", $settings.popupsEnabled)
            }

            Divider().overlay(Theme.stroke)

            if let onScorecard {
                Button {
                    withAnimation(Motion.settle) { showMenu = false }
                    onScorecard()
                } label: {
                    Label("Scorecard", systemImage: "list.number")
                        .font(OcheFont.bodyBold(15))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .foregroundStyle(Theme.textPrimary)
                }
            }

            Button {
                withAnimation(Motion.settle) { showMenu = false }
                onSettings()
            } label: {
                Label("All Settings", systemImage: "gearshape")
                    .font(OcheFont.bodyBold(15))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .padding(14)
        .frame(width: 300)
        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(accent.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
    }

    private func panelToggle(_ title: String, _ icon: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: icon)
                .font(OcheFont.bodyBold(15))
                .foregroundStyle(Theme.textPrimary)
        }
        .tint(accent)
        .frame(minHeight: 44)
    }
}
