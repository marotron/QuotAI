import SwiftUI
import QuotAICore

/// Active Cursor model deals above favourites, mirroring the Best overall
/// reference block: a collapsible "Deals" label above one sub-card per deal.
/// Deals carry no benchmark score/cost, so rows show name, family, and the
/// green picker badge label instead of invented metrics.
struct CursorBenchDealsReferenceRow: View {
    let deals: [CursorModelDeal]
    /// Benchmark score range across the deal line's effort variants, keyed by
    /// deal signature; deals absent here have no benchmark match to quote.
    var scoreRanges: [String: ClosedRange<Double>] = [:]
    let isExpanded: Bool
    /// First-click spotlight from the bright Deals button.
    var isHighlighted: Bool = false
    let onToggle: () -> Void

    /// Matches the on-pace bar green (`UsageBarRGB.onPace`).
    private static let dealGreen = Color(red: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255)

    @Environment(\.colorScheme) private var colorScheme

    private var uniqueDeals: [CursorModelDeal] {
        var seen = Set<String>()
        return deals.filter { seen.insert($0.signature).inserted }
    }

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Button(action: onToggle) {
                    HStack(spacing: 3) {
                        Text("Deals")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(secondaryText)
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 7, weight: .semibold))
                            .foregroundStyle(secondaryText)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(isExpanded ? "Hide deals" : "Show deals")
                .accessibilityLabel("Deals")
                .accessibilityValue(isExpanded ? "Shown" : "Hidden")
                Spacer(minLength: 8)
            }

            if isExpanded {
                // Re-render every minute so the countdown stays precise
                // while the panel stays open; the finest unit shown is
                // minutes, so a faster tick would only churn layout.
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(uniqueDeals, id: \.signature) { deal in
                            dealRow(deal, now: context.date)
                        }
                    }
                }
            }
        }
        .padding(isHighlighted ? 6 : 0)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHighlighted ? Self.dealGreen.opacity(0.07) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHighlighted ? Self.dealGreen : Color.clear, lineWidth: 1.5)
        )
        .accessibilityElement(children: .contain)
    }

    private func dealRow(_ deal: CursorModelDeal, now: Date) -> some View {
        let family = CursorBenchModelFamily.classify(deal.displayName)
        let rgb = family.sRGB
        let familyColor = Color(red: rgb.r, green: rgb.g, blue: rgb.b)
        let duration = CursorModelDealMatcher.freeDurationText(badgeLabel: deal.badgeLabel, now: now)
        let deadline = CursorModelDealMatcher.freeDeadlineText(badgeLabel: deal.badgeLabel, now: now)
        return HStack(spacing: 6) {
            Image(systemName: "tag.fill")
                .font(.system(size: CursorBenchFavoriteRow.starPointSize, weight: .semibold))
                .foregroundStyle(Self.dealGreen)
                .frame(width: 14, height: 14)

            Text(deal.displayName)
                .font(.system(size: 10))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .layoutPriority(-1)

            Text(family.label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(familyColor)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Capsule().fill(familyColor.opacity(0.14)))

            Spacer(minLength: 0)

            if let range = scoreRanges[deal.signature] {
                Text(scoreRangeLabel(range))
                    .font(.system(size: 9).monospacedDigit())
                    .lineLimit(1)
                    .foregroundStyle(secondaryText)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.10)))
                    .layoutPriority(2)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(deal.badgeLabel)
                    .font(.system(size: 9, weight: .bold))

                if let duration {
                    Text("·")
                        .font(.system(size: 9))
                        .accessibilityHidden(true)
                    Text(duration)
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                }
            }
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Self.dealGreen))
            .layoutPriority(2)
            .help(deadline ?? deal.badgeLabel)
        }
        .cursorBenchSubCard(minHeight: 0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(deal, family: family, deadline: deadline, duration: duration))
    }

    /// Lowest → highest benchmark score across the deal line's efforts;
    /// a single variant collapses to its one score.
    private func scoreRangeLabel(_ range: ClosedRange<Double>) -> String {
        if range.lowerBound == range.upperBound {
            return String(format: "%.1f%%", range.lowerBound)
        }
        return String(format: "%.1f–%.1f%%", range.lowerBound, range.upperBound)
    }

    private func accessibilityLabel(
        _ deal: CursorModelDeal, family: CursorBenchModelFamily, deadline: String?, duration: String?
    ) -> String {
        var parts = [deal.displayName, family.label, deadline ?? deal.badgeLabel]
        if let duration { parts.append(duration) }
        if let range = scoreRanges[deal.signature] {
            if range.lowerBound == range.upperBound {
                parts.append(String(format: "score %.1f percent", range.lowerBound))
            } else {
                parts.append(String(format: "score range %.1f to %.1f percent", range.lowerBound, range.upperBound))
            }
        }
        return parts.joined(separator: ", ")
    }
}
