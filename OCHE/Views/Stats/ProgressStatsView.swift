import SwiftUI
import SwiftData

/// One player's progress: per week, per practised double and in the Barney
/// Challenge.
struct ProgressStatsView: View {
    let name: String

    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    private enum Tab: String, CaseIterable {
        case weeks = "Weeks"
        case doubles = "Doubles"
        case barney = "Barney"
    }

    @State private var tab: Tab = .weeks

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                Picker("Show", selection: $tab) {
                    ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                FitOrScroll {
                    VStack(spacing: 8) {
                        content
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(Spacing.lg)
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var content: some View {
        let summaries = matches.map(\.summary)
        switch tab {
        case .weeks: weeks(WeekRecord.weeks(for: name, in: summaries))
        case .doubles: doubles(DoubleStats.records(for: name, in: summaries))
        case .barney: barney(BarneyRecord.of(name, in: summaries))
        }
    }

    @ViewBuilder
    private func weeks(_ records: [WeekRecord]) -> some View {
        if records.isEmpty {
            empty("No matches yet.")
        } else {
            ForEach(records) { week in
                row(
                    "Week of \(week.start.formatted(.dateTime.day().month(.abbreviated)))",
                    week.matches == 1 ? "1 match" : "\(week.matches) matches",
                    [
                        ("AVERAGE", week.average.map { String(format: "%.1f", $0) } ?? "—"),
                        ("BEST FINISH", week.bestCheckout > 0 ? "\(week.bestCheckout)" : "—")
                    ]
                )
            }
        }
    }

    @ViewBuilder
    private func doubles(_ records: [DoubleRecord]) -> some View {
        if records.isEmpty {
            empty("Play Doubles Practice to find your weakest double.")
        } else {
            Text("Weakest first")
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    VStack(spacing: 0) {
                        Text(DoublesEngine.label(record.target))
                            .font(OcheFont.heading(20))
                            .foregroundStyle(index == 0 ? Theme.bust : Theme.textPrimary)
                        Text(String(format: "%.0f%%", record.rate * 100))
                            .font(OcheFont.scoreDisplay(28))
                        Text("\(record.hits) of \(record.attempts)")
                            .font(OcheFont.body(12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .cardStyle(cornerRadius: Corner.lg)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder
    private func barney(_ record: BarneyRecord) -> some View {
        if record.games == 0 {
            empty("Play the Barney Challenge to set a score to beat.")
        } else {
            row(
                "Barney Challenge",
                record.games == 1 ? "1 game" : "\(record.games) games",
                [
                    ("BEST TOTAL", "\(record.bestTotal)"),
                    ("BEST NUMBER", record.bestNumber.map { "\($0.target == 25 ? "Bull" : "\($0.target)"): \($0.points)" } ?? "—")
                ]
            )
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(BarneyState.targets, id: \.self) { target in
                    VStack(spacing: 0) {
                        Text(target == 25 ? "Bull" : "\(target)")
                            .font(OcheFont.body(13))
                            .foregroundStyle(Theme.textSecondary)
                        Text(record.bestPerNumber[target].map(String.init) ?? "—")
                            .font(OcheFont.heading(22))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .cardStyle(cornerRadius: Corner.lg)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func row(_ title: String, _ note: String, _ values: [(String, String)]) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(OcheFont.bodyBold(15))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(note)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 4)
            ForEach(values, id: \.0) { label, value in
                VStack(spacing: 0) {
                    Text(value)
                        .font(OcheFont.heading(20))
                        .lineLimit(1)
                    Text(label)
                        .font(OcheFont.label(11))
                        .foregroundStyle(Theme.textTertiary)
                }
                .frame(minWidth: 74)
            }
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.lg)
        .accessibilityElement(children: .combine)
    }

    private func empty(_ text: String) -> some View {
        Text(text)
            .font(OcheFont.body(15))
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }
}
