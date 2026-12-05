import SwiftUI
import AppKit

// MARK: - Throwaway native proto (PANEL_PREVIEW only)
// Mirrors `.scratch/.../blocked-sibling-chrome` G2 family + B+C at Cards size.
// Simulated state only — does not read live quota.

private enum TimeoutChipStyle {
    case none
    case inkOnYellow
    case yellowOnInk
    /// Prefix muted; only the datetime stamp is hazard-painted.
    case timeOnlyInkOnYellow
    case timeOnlyYellowOnInk
}

private enum BlockedSiblingVariant: String, CaseIterable, Identifiable {
    /// HTML matrix — Liked (black on yellow timeout chip).
    case g2 = "G2"
    /// G2 + tape rails/text span over used fill (colors stay; no % used).
    case g2e = "G2e"
    /// Same Weekly tape; yellow on black timeout chip.
    case g2k = "G2k"
    /// Same Weekly tape; only datetime stamp black on yellow.
    case g2t = "G2t"
    /// Same as G2t; 5h elapsed remain is plain grey (no red hatch).
    case g2tg = "G2tg"
    /// Same Weekly tape; only datetime stamp yellow on black.
    case g2tk = "G2tk"
    case g2s = "G2s"
    case g2p = "G2p"
    case bc = "B+C"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .g2: return "G2 · Weekly tape · ink-on-yellow timeout"
        case .g2e: return "G2e · G2 + tape chrome over used"
        case .g2k: return "G2k · Weekly tape · yellow-on-ink timeout"
        case .g2t: return "G2t · Weekly tape · ink-on-yellow times only"
        case .g2tg: return "G2tg · G2t + grey 5h remain"
        case .g2tk: return "G2tk · Weekly tape · yellow-on-ink times only"
        case .g2s: return "G2s · Left-tape · static"
        case .g2p: return "G2p · Left-tape · scroll"
        case .bc: return "B+C · Color + lock + caption"
        }
    }

    var tag: String {
        switch self {
        case .g2e: return "Chosen"
        case .bc: return "Prior"
        default: return "Explore"
        }
    }

    var blurb: String {
        switch self {
        case .g2:
            return "5h org red usage + tape-yellow time-left; Weekly leftover tape (edge-to-edge scroll in that segment); full chip “Resets in 2h 11m at 20:58” — soft Resets in/at, bold times."
        case .g2e:
            return "Same as G2; Weekly keeps grey used + yellow leftover colors; black rails + scrolling text span the full bar (including used); no “64% used” label."
        case .g2k:
            return "Same as G2; full chip = yellow on black."
        case .g2t:
            return "Same as G2; countdown + datetime black on yellow as “2h 11m at 20:58”; “Resets in” stays muted."
        case .g2tg:
            return "Same as G2t; 5h elapsed remain is quiet grey (no yellow) for side-by-side with G2t."
        case .g2tk:
            return "Same as G2; countdown + datetime yellow on black as “2h 11m at 20:58”; “Resets in” stays muted."
        case .g2p:
            return "Same as G2; full ink-on-yellow timeout chip."
        case .g2s:
            return "Same as G2; leftover tape uses static copy; full ink-on-yellow timeout chip."
        case .bc:
            return "Keep over/orange fill; one lock on the used frontier; light wash; caption names the lock."
        }
    }

    var tapeStatic: Bool { self == .g2s }
    /// Weekly leftover uses hazard tape (not B+C lock).
    var usesWeeklyTape: Bool { self != .bc }
    /// Rails + ink text span full Weekly bar over kept grey/yellow colors.
    var tapeSpanChrome: Bool { self == .g2e }
    /// 5h elapsed remaining segments — tape yellow default; grey quiet control for G2tg.
    var fiveRemainStyle: ProtoRemainStyle {
        switch self {
        case .g2tg: return .none
        case .bc: return .red
        default: return .yellow
        }
    }

    var timeoutChip: TimeoutChipStyle {
        switch self {
        case .g2, .g2e, .g2s, .g2p: return .inkOnYellow
        case .g2k: return .yellowOnInk
        case .g2t, .g2tg: return .timeOnlyInkOnYellow
        case .g2tk: return .timeOnlyYellowOnInk
        case .bc: return .none
        }
    }
}

private enum ProtoPalette {
    static let panelW: CGFloat = 470
    static let barH: CGFloat = 14
    static let tapeYellow = Color(red: 0xf0 / 255, green: 0xc4 / 255, blue: 0x00 / 255)
    static let tapeBlocked = Color(red: 0xff / 255, green: 0xcc / 255, blue: 0x33 / 255)
    static let tapeInk = Color(red: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255)
    static let red = Color(red: 0xff / 255, green: 0x45 / 255, blue: 0x3a / 255)
    static let orange = Color(red: 0xff / 255, green: 0x9f / 255, blue: 0x0a / 255)
    static let grey = Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    static let elapsed = Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    static let elapsedGap = Color(red: 0xd1 / 255, green: 0xd1 / 255, blue: 0xd6 / 255)
    static let usedPct = 64
    static let fiveRemainStart = 0.58
    static let weeklyElapsed = 0.58
}

enum BlockedSiblingChromeSceneID {
    static let window = "blocked-sibling-chrome-proto"
}

struct BlockedSiblingChromePrototypeRoot: View {
    @State private var variant: BlockedSiblingVariant = .g2
    @State private var showFive = true
    @State private var appearance: ProtoAppearance = .system
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("BLOCKED SIBLING CHROME · SWIFT PROTO")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)

                Text("Native throwaway — Cards width \(Int(ProtoPalette.panelW))pt · bar \(Int(ProtoPalette.barH))pt. Does not change shipping chrome.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                controls

                Text("Selected: \(variant.title)")
                    .font(.system(size: 12, weight: .semibold))
                Text(variant.blurb)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                codexCard(variant: variant)
                    .frame(width: ProtoPalette.panelW - 24)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Divider().padding(.vertical, 4)

                Text("Compare · all variants")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: ProtoPalette.panelW - 24), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(BlockedSiblingVariant.allCases) { item in
                        VariantTile(
                            item: item,
                            selected: item == variant,
                            showFive: showFive
                        ) {
                            variant = item
                        }
                    }
                }
            }
            .padding(14)
            .frame(width: ProtoPalette.panelW)
        }
        .frame(minWidth: ProtoPalette.panelW, idealWidth: ProtoPalette.panelW)
        .preferredColorScheme(appearance.scheme)
        .navigationTitle("Blocked sibling · Swift proto")
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Variant", selection: $variant) {
                ForEach(BlockedSiblingVariant.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 16) {
                Toggle("Show exhausted 5h", isOn: $showFive)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))

                Picker("Appearance", selection: $appearance) {
                    ForEach(ProtoAppearance.allCases) { mode in
                        Text(mode.rawValue.capitalized).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 160)
            }
        }
    }

    private func codexCard(variant: BlockedSiblingVariant) -> some View {
        ProtoCodexPairCard(variant: variant, showFive: showFive)
    }
}

private struct VariantTile: View {
    var item: BlockedSiblingVariant
    var selected: Bool
    var showFive: Bool
    var onSelect: () -> Void

    private var badge: String { selected ? "SELECTED" : item.tag.uppercased() }
    private var badgeTint: Bool { selected || item == .g2 }

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(badge)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(badgeTint ? Color.accentColor : Color.secondary)
                }
                ProtoCodexPairCard(variant: item, showFive: showFive)
                Text(item.blurb)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        selected ? Color.accentColor : Color.primary.opacity(0.12),
                        lineWidth: selected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ProtoCodexPairCard: View {
    var variant: BlockedSiblingVariant
    var showFive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Codex")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("one card")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 8)

            if showFive {
                fiveBlock
                Rectangle()
                    .fill(Color.primary.opacity(0.12))
                    .frame(height: 1)
                    .padding(.vertical, 8)
            }

            weeklyBlock
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private var fiveBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("5-hour · exhausted")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            ProtoUsageBar(
                usedPct: 100,
                title: "5-hour",
                fill: ProtoPalette.red,
                leftLabelColor: .white.opacity(0.85)
            )

            ProtoElapsedBar(
                fraction: ProtoPalette.fiveRemainStart,
                remainStyle: variant.fiveRemainStyle
            )

            HStack(alignment: .center, spacing: 8) {
                Text("58% elapsed · 2h 49m")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                ProtoTimeoutChip(style: variant.timeoutChip)
            }
        }
    }

    private var weeklyBlock: some View {
        let wash = !variant.usesWeeklyTape
        return VStack(alignment: .leading, spacing: 6) {
            Text("Weekly · blocked")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            if variant.usesWeeklyTape {
                ProtoWeeklyLeftTapeBar(
                    usedPct: ProtoPalette.usedPct,
                    staticText: variant.tapeStatic,
                    spanChrome: variant.tapeSpanChrome,
                    message: "WEEKLY BLOCKED — WAITS ON 5-HOUR RESET"
                )
            } else {
                ProtoUsageBar(
                    usedPct: ProtoPalette.usedPct,
                    title: "Weekly",
                    fill: ProtoPalette.orange,
                    showLock: true
                )
            }

            ProtoElapsedBar(fraction: ProtoPalette.weeklyElapsed, remainStyle: .none)

            HStack {
                Text("4d 1h left")
                Spacer()
                Text("resets Tue")
            }
            .font(.system(size: 11).monospacedDigit())
            .foregroundStyle(.secondary)

            if wash {
                Text("Blocked · waits on 5-hour")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .opacity(wash ? 0.72 : 1)
        .saturation(wash ? 0.85 : 1)
    }
}

private enum ProtoAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - 5h timeout chip

private struct ProtoTimeoutChip: View {
    var style: TimeoutChipStyle

    private let prefix = "Resets in"
    private let countdown = "2h 11m"
    private let stamp = "20:58"
    private var fullMuted: String { "\(prefix) \(countdown) · \(stamp)" }

    var body: some View {
        switch style {
        case .none:
            Text(fullMuted)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .inkOnYellow:
            fullChip(
                foreground: ProtoPalette.tapeInk,
                background: ProtoPalette.tapeYellow,
                border: Color.black.opacity(0.18)
            )
        case .yellowOnInk:
            fullChip(
                foreground: ProtoPalette.tapeYellow,
                background: ProtoPalette.tapeInk,
                border: ProtoPalette.tapeYellow.opacity(0.35)
            )
        case .timeOnlyInkOnYellow:
            timeOnlyMarks(
                foreground: ProtoPalette.tapeInk,
                background: ProtoPalette.tapeYellow,
                border: Color.black.opacity(0.18)
            )
        case .timeOnlyYellowOnInk:
            timeOnlyMarks(
                foreground: ProtoPalette.tapeYellow,
                background: ProtoPalette.tapeInk,
                border: ProtoPalette.tapeYellow.opacity(0.35)
            )
        }
    }

    /// One badge; soft “Resets in” / “at” (thinner only); bold countdown + stamp.
    private func fullChip(foreground: Color, background: Color, border: Color) -> some View {
        HStack(spacing: 4) {
            Text(prefix)
                .font(.system(size: 10, weight: .light))
            Text(countdown)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
            Text("at")
                .font(.system(size: 10, weight: .light))
            Text(stamp)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
        }
        .foregroundStyle(foreground)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(background, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(border, lineWidth: 1)
        )
    }

    private func timeOnlyMarks(foreground: Color, background: Color, border: Color) -> some View {
        HStack(spacing: 5) {
            Text(prefix)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            mark(countdown, foreground: foreground, background: background, border: border)
            Text("at")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            mark(stamp, foreground: foreground, background: background, border: border)
        }
        .lineLimit(1)
    }

    private func mark(
        _ text: String,
        foreground: Color,
        background: Color,
        border: Color
    ) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(foreground)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(background, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(border, lineWidth: 1)
            )
    }
}

// MARK: - Usage bars

private struct ProtoUsageBar: View {
    var usedPct: Int
    var title: String
    var fill: Color
    var showLock: Bool = false
    var leftLabelColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    private var track: Color {
        colorScheme == .dark
            ? Color(red: 0xb8 / 255, green: 0xb8 / 255, blue: 0xbf / 255)
            : Color.primary.opacity(0.12)
    }

    private var trackLabel: Color {
        Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
    }

    var body: some View {
        GeometryReader { geo in
            let fillW = geo.size.width * CGFloat(usedPct) / 100
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(track)

                ZStack(alignment: .trailing) {
                    Rectangle().fill(fill)
                    if showLock, fillW >= 16 {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.35), radius: 0.5, y: 0.5)
                            .padding(.trailing, 4)
                    }
                }
                .frame(width: max(fillW, 0), height: geo.size.height)

                labels(foreground: leftLabelColor ?? trackLabel)
                    .mask(
                        HStack(spacing: 0) {
                            Color.clear.frame(width: max(fillW, 0))
                            Rectangle().fill(.white)
                        }
                    )

                labels(foreground: .white)
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle().fill(.white).frame(width: max(fillW, 0))
                            Color.clear
                        }
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: ProtoPalette.barH)
    }

    private func labels(foreground: Color) -> some View {
        HStack(spacing: 4) {
            Text("\(usedPct)% used")
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(title)
                .font(.system(size: 10, weight: .medium))
            Text("\(100 - usedPct)% left")
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Weekly leftover segment — dark grey used + hazard tape on remainder.
/// When `spanChrome`, rails + ink text cover the full bar; grey/yellow colors stay; no % used.
private struct ProtoWeeklyLeftTapeBar: View {
    var usedPct: Int
    var staticText: Bool
    var spanChrome: Bool = false
    var message: String

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var track: Color {
        colorScheme == .dark
            ? Color(red: 0xb8 / 255, green: 0xb8 / 255, blue: 0xbf / 255)
            : Color.primary.opacity(0.12)
    }

    var body: some View {
        GeometryReader { geo in
            let fillW = geo.size.width * CGFloat(usedPct) / 100
            let leftW = max(geo.size.width - fillW, 0)
            ZStack(alignment: .leading) {
                if spanChrome {
                    // Leftover yellow under the right; grey used on the left.
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(ProtoPalette.tapeBlocked)
                    Rectangle()
                        .fill(ProtoPalette.grey)
                        .frame(width: max(fillW, 0), height: geo.size.height)

                    HazardTapeView(
                        message: message,
                        staticText: staticText,
                        blocked: true,
                        clearFill: true,
                        usedFraction: Double(usedPct) / 100,
                        reduceMotion: reduceMotion
                    )
                    .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(track)

                    Rectangle()
                        .fill(ProtoPalette.grey)
                        .frame(width: max(fillW, 0), height: geo.size.height)

                    Text("\(usedPct)% used")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.leading, 5)
                        .frame(width: max(fillW, 0), alignment: .leading)
                        .frame(maxHeight: .infinity)

                    HazardTapeView(
                        message: message,
                        staticText: staticText,
                        blocked: true,
                        reduceMotion: reduceMotion
                    )
                    .frame(width: leftW, height: geo.size.height)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 4,
                            topTrailingRadius: 4,
                            style: .continuous
                        )
                    )
                    .offset(x: fillW)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: ProtoPalette.barH)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Weekly blocked, waits on 5-hour reset")
        .accessibilityValue("\(usedPct)% used")
    }
}

// MARK: - Hazard tape

private struct HazardTapeView: View {
    var message: String
    var staticText: Bool
    var blocked: Bool
    /// Transparent fill so underlying grey/yellow corridor colors show through.
    var clearFill: Bool = false
    /// When clearFill, used-side rails use grey bands (not yellow). 0…1.
    var usedFraction: Double = 0
    var reduceMotion: Bool

    private var yellow: Color { blocked ? ProtoPalette.tapeBlocked : ProtoPalette.tapeYellow }

    var body: some View {
        VStack(spacing: 0) {
            // Rails stay static — only legend text scrolls.
            railRow
            legend
            railRow
        }
        .background(clearFill ? Color.clear : yellow)
        .overlay(
            Rectangle()
                .strokeBorder(Color.black.opacity(0.18), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var railRow: some View {
        if clearFill, usedFraction > 0, usedFraction < 1 {
            GeometryReader { geo in
                let usedW = geo.size.width * CGFloat(usedFraction)
                HStack(spacing: 0) {
                    HazardRailStripe(band: ProtoPalette.grey)
                        .frame(width: max(usedW, 0))
                    HazardRailStripe(band: yellow)
                        .frame(width: max(geo.size.width - usedW, 0))
                }
            }
            .frame(height: 2.5)
        } else {
            HazardRailStripe(band: yellow)
                .frame(height: 2.5)
        }
    }

    @ViewBuilder
    private var legend: some View {
        let ink = ProtoPalette.tapeInk
        let font = Font.system(size: 8, weight: .bold, design: .default).width(.condensed)
        ZStack {
            if !clearFill {
                yellow
            }
            if staticText {
                Text(message)
                    .font(font)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: .infinity)
                    .blendMode(.multiply)
            } else {
                HazardMarquee(
                    message: message,
                    font: font,
                    ink: ink,
                    reduceMotion: reduceMotion
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Static black + band-color diagonal rails (no march).
private struct HazardRailStripe: View {
    var band: Color

    var body: some View {
        Canvas { ctx, size in
            let stripe: CGFloat = 3.5
            let period: CGFloat = 7
            // -55° diagonals: black then band color.
            var path = Path()
            var x: CGFloat = -size.height * 2 - period
            while x < size.width + size.height * 2 + period {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + stripe, y: 0))
                path.addLine(to: CGPoint(x: x + stripe - size.height * 1.428, y: size.height))
                path.addLine(to: CGPoint(x: x - size.height * 1.428, y: size.height))
                path.closeSubpath()
                x += period
            }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(band))
            ctx.fill(path, with: .color(ProtoPalette.tapeInk))
        }
        .allowsHitTesting(false)
    }
}

private struct MarqueeUnitWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Seamless horizontal scroll — tiles enough units to fill the viewport (no empty run).
private struct HazardMarquee: View {
    var message: String
    var font: Font
    var ink: Color
    var reduceMotion: Bool

    /// One repeat unit (tight separator).
    private var unit: String { "\(message) · " }

    /// Points per second — keep slow; HTML tape-scroll is ~18s per half-loop.
    private let pointsPerSecond: CGFloat = 12

    @State private var unitWidth: CGFloat = 0

    var body: some View {
        TimelineView(.animation(
            minimumInterval: reduceMotion ? nil : 1.0 / 60.0,
            paused: reduceMotion || unitWidth <= 0
        )) { context in
            GeometryReader { geo in
                let travel = reduceMotion || unitWidth <= 0
                    ? 0
                    : CGFloat(context.date.timeIntervalSinceReferenceDate) * pointsPerSecond
                let x = unitWidth > 0 ? -travel.truncatingRemainder(dividingBy: unitWidth) : 0
                // Need copies covering viewport + one unit ahead so the loop never shows empty.
                let copies = unitWidth > 0
                    ? max(2, Int(ceil(geo.size.width / unitWidth)) + 1)
                    : 2
                HStack(spacing: 0) {
                    ForEach(0..<copies, id: \.self) { index in
                        Text(unit)
                            .font(font)
                            .foregroundStyle(ink)
                            .fixedSize()
                            .background(
                                Group {
                                    if index == 0 {
                                        GeometryReader { g in
                                            Color.clear.preference(
                                                key: MarqueeUnitWidthKey.self,
                                                value: g.size.width
                                            )
                                        }
                                    }
                                }
                            )
                    }
                }
                .offset(x: x)
                .blendMode(.multiply)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                .clipped()
            }
        }
        // Edge-to-edge: no horizontal gutter — text scrolls flush to the tape ends.
        .onPreferenceChange(MarqueeUnitWidthKey.self) { width in
            if width > 0, abs(width - unitWidth) > 0.5 {
                unitWidth = width
            }
        }
    }
}

// MARK: - Elapsed

private enum ProtoRemainStyle {
    case none
    case red
    /// Solid blocked-tape yellow (same fill as Weekly leftover tape; no black hazard stripes).
    case yellow
    /// Yellow + black diagonal rails — Variant G / historical compare.
    case tape
}

private struct ProtoElapsedBar: View {
    var fraction: Double
    var remainStyle: ProtoRemainStyle
    var segmentCount: Int = 24

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var gap: Color {
        colorScheme == .dark
            ? Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4a / 255)
            : ProtoPalette.elapsedGap
    }

    private var fill: Color {
        colorScheme == .dark
            ? Color(red: 0x98 / 255, green: 0x98 / 255, blue: 0x9d / 255)
            : ProtoPalette.elapsed
    }

    var body: some View {
        let onCount = Int((fraction * Double(segmentCount)).rounded())
        let stripeMotion = (remainStyle == .red || remainStyle == .tape) && !reduceMotion
        // Wrap by the drawn stripe period so the loop is seamless (no 0.9s snap-back).
        let period: CGFloat = remainStyle == .tape ? 7 : 10
        let pointsPerSecond: CGFloat = 4
        TimelineView(.animation(
            minimumInterval: stripeMotion ? 1.0 / 60.0 : 3600,
            paused: !stripeMotion
        )) { context in
            let travel = stripeMotion
                ? CGFloat(context.date.timeIntervalSinceReferenceDate) * pointsPerSecond
                : 0
            let offset = period > 0 ? travel.truncatingRemainder(dividingBy: period) : 0
            HStack(spacing: 1.5) {
                ForEach(0..<segmentCount, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(segmentFill(index: i, onCount: onCount))
                        .overlay {
                            if i >= onCount {
                                remainOverlay(offset: offset)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 1, style: .continuous))
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    private func segmentFill(index: Int, onCount: Int) -> Color {
        if index < onCount { return fill }
        switch remainStyle {
        case .none: return gap
        case .yellow: return ProtoPalette.tapeBlocked
        case .red, .tape: return Color.clear
        }
    }

    @ViewBuilder
    private func remainOverlay(offset: CGFloat) -> some View {
        switch remainStyle {
        case .none, .yellow:
            EmptyView()
        case .red:
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ProtoPalette.red))
                var path = Path()
                let cell: CGFloat = 10
                var x: CGFloat = -cell + offset
                while x < size.width + cell {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + 3, y: 0))
                    path.addLine(to: CGPoint(x: x + 3 - size.height, y: size.height))
                    path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                    path.closeSubpath()
                    x += cell
                }
                ctx.fill(path, with: .color(Color.white.opacity(0.35)))
            }
        case .tape:
            Canvas { ctx, size in
                let yellow = ProtoPalette.tapeYellow
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(yellow))
                var path = Path()
                let period: CGFloat = 7
                let band: CGFloat = 3.5
                var x: CGFloat = -size.height * 2 + offset
                while x < size.width + size.height * 2 {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + band, y: 0))
                    path.addLine(to: CGPoint(x: x + band - size.height * 1.428, y: size.height))
                    path.addLine(to: CGPoint(x: x - size.height * 1.428, y: size.height))
                    path.closeSubpath()
                    x += period
                }
                ctx.fill(path, with: .color(ProtoPalette.tapeInk))
            }
        }
    }
}
