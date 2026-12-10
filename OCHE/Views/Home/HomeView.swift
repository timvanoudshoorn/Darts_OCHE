import SwiftUI

/// App entry screen — the real main menu: branding, then Play / Stats /
/// Settings as actual buttons (not a tab bar). "Play" drills into
/// `ModeSelectView` for the full game-mode list; Stats and Settings present
/// as sheets, same as before.
struct HomeView: View {
    @StateObject private var router = AppRouter()
    @State private var showSettings = false
    @State private var showStats = false
    @State private var appeared = false

    /// Surfaced on the home footer so a freshly sideloaded build is provably
    /// the new one (reads CFBundleShortVersionString / CFBundleVersion).
    private var versionString: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) · build \(b)"
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            ZStack {
                AmbientBackground()

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    hero
                        .padding(.bottom, 36)

                    VStack(spacing: 12) {
                        // One clear primary action, two quieter secondary tiles.
                        NavigationLink(value: Route.modeSelect) {
                            MenuButton(title: "Play", icon: "play.fill", style: .primary)
                        }
                        .buttonStyle(SquashButtonStyle())

                        HStack(spacing: 12) {
                            Button { showStats = true } label: {
                                MenuTile(title: "Stats", icon: "chart.bar.xaxis")
                            }
                            .buttonStyle(SquashButtonStyle())

                            Button { showSettings = true } label: {
                                MenuTile(title: "Settings", icon: "gearshape.fill")
                            }
                            .buttonStyle(SquashButtonStyle())
                        }
                    }
                    .padding(.horizontal, 24)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                    .animation(Motion.reveal.delay(0.1), value: appeared)

                    Spacer(minLength: 0)

                    Text("DART MASTERS · \(versionString)")
                        .font(OcheFont.label(11))
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .modeSelect:
                    ModeSelectView()
                case .setup(let mode):
                    SetupView(mode: mode)
                case .bullThrow(let mode, let config):
                    ThrowForBullView(mode: mode, config: config)
                case .play(let mode, let config):
                    GameRouterView(mode: mode, config: config)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .tint(Theme.textPrimary)
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
            .sheet(isPresented: $showStats) {
                StatsView()
            }
        }
        .environmentObject(router)
        .preferredColorScheme(.dark)
        .onAppear { appeared = true }
    }

    /// Hero header: a real, upright dartboard (20 at the top) above the
    /// wordmark. Static on purpose: spinning loses the board's orientation
    /// and is decoration, not information.
    private var hero: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.cyan.opacity(0.22))
                    .frame(width: 250, height: 250)
                    .blur(radius: 44)
                Dartboard()
                    .frame(width: 250, height: 250)
                    .shadow(color: .black.opacity(0.6), radius: 18, y: 8)
            }
            .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text("DART MASTERS")
                    .font(OcheFont.scoreDisplay(34))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("Pick a mode and start throwing.")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

/// Compact secondary tile (icon over title) for Stats and Settings.
private struct MenuTile: View {
    let title: String
    let icon: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.textSecondary)
            Text(title.uppercased())
                .font(OcheFont.heading(15))
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(
            RoundedRectangle(cornerRadius: Corner.lg)
                .fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.35), radius: 8, y: 5)
    }
}

/// A main-menu row: icon, title, chevron. `.primary` gets a solid brand-accent
/// fill (the one moment of color-as-action on this screen); `.secondary`
/// stays a flat surface tile, matching Direction F's "glow/fill is reserved
/// for the primary action" principle.
private struct MenuButton: View {
    enum Style { case primary, secondary }

    let title: String
    let icon: String
    let style: Style

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .frame(width: 22)
            Text(title.uppercased())
                .font(OcheFont.heading(17))
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .bold))
                .opacity(0.6)
        }
        .foregroundStyle(style == .primary ? Color.black : Theme.textPrimary)
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, 17)
        .background(
            RoundedRectangle(cornerRadius: Corner.lg)
                .fill(style == .primary
                    ? AnyShapeStyle(LinearGradient(
                        colors: [Theme.cyan, Theme.cyan.opacity(0.82)],
                        startPoint: .top, endPoint: .bottom))
                    : AnyShapeStyle(LinearGradient(
                        colors: [Theme.surfaceElevated, Theme.surface],
                        startPoint: .top, endPoint: .bottom))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: Corner.lg)
                .strokeBorder(
                    style == .primary ? Color.white.opacity(0.25) : Color.white.opacity(0.08),
                    lineWidth: 1
                )
        )
        .shadow(color: style == .primary ? Theme.cyan.opacity(0.4) : Color.black.opacity(0.35), radius: style == .primary ? 16 : 8, y: 5)
    }
}

#Preview {
    HomeView()
        .environmentObject(SettingsStore())
}
