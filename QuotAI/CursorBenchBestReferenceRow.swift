import SwiftUI
import QuotAICore

/// Original CursorBench ranking page (opened from the benchmark meta line).
enum CursorBenchRankingLink {
    static let url = URL(string: "https://cursor.com/cursorbench")!

    /// Benchmark name as the underlined link, followed by plain meta text (shared by Favourites and Rankings).
    static func metaText(benchmark: String, rest: String, tint: Color) -> Text {
        var text = AttributedString(benchmark)
        text.link = url
        text.underlineStyle = .single
        text.foregroundColor = tint
        text.append(AttributedString(rest))
        return Text(text)
    }
}

enum CursorBenchBestOverall {
    /// Highest score in the unfiltered list; ties keep the first (ranked) entry.
    static func best(in fixture: CursorBenchFixture) -> CursorBenchModel? {
        fixture.models.reduce(nil as CursorBenchModel?) { current, candidate in
            guard let current else { return candidate }
            return candidate.score > current.score ? candidate : current
        }
    }
}

/// Best-overall reference above favourites: highest CursorBench score from the unfiltered full list.
/// "Best overall" label row (optional trailing meta) sits above a 41pt sub-card whose rows mirror
/// `CursorBenchFavoriteRow` (line 1 icon/name/family/score/price, line 2 tokens/steps).
struct CursorBenchBestReferenceRow<Trailing: View>: View {
    let model: CursorBenchModel
    /// When false the label stays and the sub-card hides (label acts as a show/hide button).
    let isExpanded: Bool
    /// Non-nil makes the "Best overall" label a button.
    let onToggle: (() -> Void)?
    private let trailing: Trailing

    @Environment(\.colorScheme) private var colorScheme

    init(
        model: CursorBenchModel,
        isExpanded: Bool = true,
        onToggle: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.model = model
        self.isExpanded = isExpanded
        self.onToggle = onToggle
        self.trailing = trailing()
    }

    private var family: CursorBenchModelFamily {
        CursorBenchModelFamily.classify(model.model)
    }

    private var familyColor: Color {
        let rgb = family.sRGB
        return Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let onToggle {
                    Button(action: onToggle) {
                        HStack(spacing: 3) {
                            Text("Best overall")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(secondaryText)
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 7, weight: .semibold))
                                .foregroundStyle(secondaryText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(isExpanded ? "Hide best overall" : "Show best overall")
                    .accessibilityLabel("Best overall")
                    .accessibilityValue(isExpanded ? "Shown" : "Hidden")
                } else {
                    Text("Best overall")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
                Spacer(minLength: 8)
                trailing
            }

            if isExpanded {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: CursorBenchFavoriteRow.starPointSize, weight: .semibold))
                        .foregroundStyle(familyColor)
                        .frame(width: 14, height: 14)

                    Text(model.model)
                        .font(.system(size: 10))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                        .layoutPriority(-1)

                    familyPill

                    Spacer(minLength: 0)

                    metricBadge(text: String(format: "%.1f%%", model.score))
                        .layoutPriority(2)
                    metricBadge(text: CursorBenchChartZoom.moneyTickLabel(model.costPerTask))
                        .layoutPriority(2)
                }

                HStack(spacing: 6) {
                    if let tokens = model.tokensPerTask {
                        Text("\(tokens.formatted()) tokens")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(secondaryText)
                    }
                    if let steps = model.stepsPerTask {
                        Text("\(steps.formatted()) steps")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(secondaryText)
                    }
                    if model.tokensPerTask == nil, model.stepsPerTask == nil {
                        Text("No extra stats")
                            .font(.system(size: 9))
                            .foregroundStyle(secondaryText)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 20)
            }
            .cursorBenchSubCard()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var familyPill: some View {
        Text(family.label)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(familyColor)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(familyColor.opacity(0.14)))
    }

    private var accessibilitySummary: String {
        var parts = [
            "Best overall",
            model.model,
            family.label,
            String(format: "score %.1f percent", model.score),
            CursorBenchChartZoom.moneyTickLabel(model.costPerTask),
        ]
        if let tokens = model.tokensPerTask {
            parts.append("\(tokens.formatted()) tokens")
        }
        if let steps = model.stepsPerTask {
            parts.append("\(steps.formatted()) steps")
        }
        return parts.joined(separator: ", ")
    }

    private func metricBadge(text: String) -> some View {
        Text(text)
            .font(.system(size: 9).monospacedDigit())
            .lineLimit(1)
            .foregroundStyle(secondaryText)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color.primary.opacity(0.10)))
    }
}

extension CursorBenchBestReferenceRow where Trailing == EmptyView {
    init(model: CursorBenchModel, isExpanded: Bool = true, onToggle: (() -> Void)? = nil) {
        self.init(model: model, isExpanded: isExpanded, onToggle: onToggle) { EmptyView() }
    }
}

extension View {
    /// Shared sub-card look for CursorBench best-overall and detail cards: 5% tint, 5pt radius, 41pt minimum height.
    /// Single-line cards (deal rows) pass `minHeight: 0` so they hug their line instead of stretching to the two-line height.
    func cursorBenchSubCard(minHeight: CGFloat = 41) -> some View {
        self
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
    }
}
