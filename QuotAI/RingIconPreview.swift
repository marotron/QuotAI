#if DEBUG

import QuotAICore
import SwiftUI

/// Interactive Xcode preview for the menu-bar deal countdown tag.
/// Open this file and show the Canvas: controls on the left (grouped as
/// Scene / Tag fill / Tag text / Layout / Shape & back tag), rendered tag on
/// the right. Controls restyle the real `RingIcon.image` output live.
/// Defaults mirror the shipped look (`RingIcon.DealTagGeometry.default`);
/// copy chosen values back into `Metrics` / `DealTagGeometry.default` to
/// lock a look in.
struct DealTagPreviewView: View {
    private enum Sample: String, CaseIterable {
        case daysHours = ">24h · 4d/13h"
        case hoursMins = "<24h · 13h/45m"
        case wideLine = "Wide · 45m"
        case singleDay = "Single · 4d"
        case singleHour = "Single · 13h"
        case underHour = "Under 1h · 45m"

        /// Segmented-picker label (the popup picker crashed the preview host).
        var shortLabel: String {
            switch self {
            case .daysHours: return "4d/13h"
            case .hoursMins: return "13h/45m"
            case .wideLine: return "Wide"
            case .singleDay: return "4d"
            case .singleHour: return "13h"
            case .underHour: return "45m"
            }
        }

        var lines: [String] {
            switch self {
            case .daysHours: return ["4d", "13h"]
            case .hoursMins: return ["13h", "45m"]
            case .wideLine: return ["45m", "3h"]
            case .singleDay: return ["4d"]
            case .singleHour: return ["13h"]
            case .underHour: return ["45m"]
            }
        }

        /// Demo total behind the sample, for the Single + Level variant:
        /// the floored value shows in the tag, the remainder within that
        /// unit fills the level. Single-value samples carry the same
        /// remainder as their two-line counterparts (the under-hour one
        /// adds 30s so the minutes-level steps are visible).
        var totalSeconds: TimeInterval {
            switch self {
            case .daysHours: return 4 * 86_400 + 13 * 3_600
            case .hoursMins: return 13 * 3_600 + 45 * 60
            case .wideLine: return 3 * 3_600 + 45 * 60
            case .singleDay: return 4 * 86_400 + 13 * 3_600
            case .singleHour: return 13 * 3_600 + 45 * 60
            case .underHour: return 45 * 60 + 30
            }
        }
    }

    private enum UnitStyle: String, CaseIterable {
        case full = "Full"
        case short = "Letter"
        case mixed = "Mixed"
    }

    /// Unit label form under flip-card values: 1 letter, short or full word.
    private enum FlipUnitStyle: String, CaseIterable {
        case letter = "Letter"
        case short = "Short"
        case full = "Full"
    }

    // Scene
    @State private var style: RingIcon.DealBesideStyle = .verticalTag
    @State private var sample: Sample = .daysHours
    @State private var separateDials = false
    @State private var darkBar = true
    @State private var showOrdinary = true

    // Tag fill
    @State private var renderMode: RingIcon.DealTagRenderMode = .solid
    @State private var contourTextUsesTagColor = false
    @State private var levelPct: Double = 100
    @State private var contourWidth: Double = 0.8
    @State private var showAllVariants = false
    @State private var tagColor = Color(nsColor: NSColor(srgbRed: 24 / 255, green: 113 / 255, blue: 45 / 255, alpha: 1))
    @State private var tagDarker = false
    @State private var tagOpacityPct: Double = 100

    // Tag text
    @State private var emphasizeFirstNumber = true
    @State private var matchReadingRows = true
    @State private var singleUnit = false
    @State private var unitFirst = false
    @State private var unitStyle: UnitStyle = .full
    @State private var fontSize: Double = 10
    @State private var secondLineSize: Double = 8
    @State private var unitFontSize: Double = 8
    @State private var unitFirstSize: Double = 8
    @State private var lineSpacing: Double = 9
    @State private var valueSqueezePct: Double = 100
    @State private var unitSqueezePct: Double = 100
    @State private var valueKern: Double = -0.25
    @State private var unitKern: Double = 0
    @State private var textOpacityPct: Double = 100
    @State private var unitTextOpacityPct: Double = 100
    @State private var textColor = Color.white
    @State private var textLighter = false
    @State private var unitTextColor = Color.white
    @State private var textAlignment: RingIcon.DealTagTextAlignment = .centre

    // Flip-calendar trial (on by default so the new look shows immediately)
    @State private var flipCards = true
    @State private var padZeros = true
    @State private var flipLayout: RingIcon.DealTagLayout = .apexLeft
    @State private var flipUnitStyle: FlipUnitStyle = .short
    @State private var flipSegmentGap: Double = 1.1
    @State private var sidewaysTagHeight: Double = 13
    @State private var showLayoutVariants = false
    @State private var zeroOpacityPct: Double = 33
    @State private var zeroTextColor = Color.white
    @State private var flipperBoxColor = Color.black
    @State private var flipperBoxOpacityPct: Double = 90
    @State private var flipperGradientPct: Double = 100
    @State private var flipperGradientSpreadPct: Double = 50
    @State private var flipperGradientFlipped = false
    @State private var flipUnitGap: Double = 1.2

    // Layout
    @State private var widthAdjustment: Double = 0
    @State private var sidePadding: Double = Double(RingIcon.DealTagGeometry.default.sidePadding)
    @State private var minWidth: Double = 11.9
    @State private var lift: Double = 1.7
    @State private var extraTextRaise: Double = -1
    @State private var bottomInset: Double = 0
    @State private var tagVerticalOffset: Double = -0.5
    @State private var textVerticalOffset: Double = 0
    @State private var contentHorizontalOffset: Double = 0

    // Shape & back tag
    @State private var apexDegrees: Double = 120
    @State private var holeScale: Double = Double(RingIcon.DealTagGeometry.default.holeScale)
    @State private var backAngle: Double = -6
    @State private var backShade: Double = Double(RingIcon.DealTagGeometry.default.backTagShade)
    @State private var cornerRadius: Double = 2

    private var geometry: RingIcon.DealTagGeometry {
        let ink = NSColor(tagColor).usingColorSpace(.sRGB) ?? NSColor(tagColor)
        // Shade toggles: blend the picked colours before they reach the tag
        // (35% toward black for the tag, toward white for the text).
        let tagInk = tagDarker ? (ink.blended(withFraction: 0.35, of: .black) ?? ink) : ink
        let pickedTextInk = NSColor(textColor).usingColorSpace(.sRGB) ?? NSColor(textColor)
        let textInk = textLighter ? (pickedTextInk.blended(withFraction: 0.35, of: .white) ?? pickedTextInk) : pickedTextInk
        let unitInk = NSColor(unitTextColor).usingColorSpace(.sRGB) ?? NSColor(unitTextColor)
        let zeroInk = NSColor(zeroTextColor).usingColorSpace(.sRGB) ?? NSColor(zeroTextColor)
        let boxInk = NSColor(flipperBoxColor).usingColorSpace(.sRGB) ?? NSColor(flipperBoxColor)
        var result = RingIcon.DealTagGeometry(
            sidePadding: CGFloat(sidePadding),
            minWidth: CGFloat(minWidth),
            lift: CGFloat(lift),
            apexDegrees: CGFloat(apexDegrees),
            fontSize: CGFloat(fontSize),
            extraTextRaise: CGFloat(extraTextRaise),
            holeScale: CGFloat(holeScale),
            bottomInset: CGFloat(bottomInset),
            backTagAngleDegrees: CGFloat(backAngle),
            backTagShade: CGFloat(backShade),
            cornerRadius: CGFloat(cornerRadius),
            renderMode: renderMode,
            levelFraction: CGFloat(levelPct / 100),
            contourTextUsesTagColor: contourTextUsesTagColor,
            tagColorRed: tagInk.redComponent,
            tagColorGreen: tagInk.greenComponent,
            tagColorBlue: tagInk.blueComponent
        )
        result.previewEmphasizeFirstNumber = emphasizeFirstNumber
        result.previewLineSpacing = CGFloat(lineSpacing)
        result.previewMatchReadingRows = matchReadingRows
        result.previewSingleUnit = singleUnit
        result.previewUnitFontSize = CGFloat(unitFontSize)
        result.previewUnitFirstFontSize = CGFloat(unitStyle == .mixed ? unitFirstSize : unitFontSize)
        result.previewWidthAdjustment = CGFloat(widthAdjustment)
        result.previewUnitFirst = unitFirst
        result.previewValueHorizontalScale = CGFloat(valueSqueezePct / 100)
        result.previewUnitHorizontalScale = CGFloat(unitSqueezePct / 100)
        result.previewValueExtraKern = CGFloat(valueKern)
        result.previewUnitExtraKern = CGFloat(unitKern)
        result.previewTextOpacity = CGFloat(textOpacityPct / 100)
        result.previewTagOpacity = CGFloat(tagOpacityPct / 100)
        result.previewTextColorRed = textInk.redComponent
        result.previewTextColorGreen = textInk.greenComponent
        result.previewTextColorBlue = textInk.blueComponent
        result.previewSecondLineFontSize = CGFloat(secondLineSize)
        result.previewUnitTextOpacity = CGFloat(unitTextOpacityPct / 100)
        result.previewUnitTextColorRed = unitInk.redComponent
        result.previewUnitTextColorGreen = unitInk.greenComponent
        result.previewUnitTextColorBlue = unitInk.blueComponent
        result.previewTextAlignment = textAlignment
        result.previewContourWidth = CGFloat(contourWidth)
        result.previewFlipCards = flipCards
        result.previewFlipLayout = flipLayout
        result.previewFlipSegmentGap = CGFloat(flipSegmentGap)
        result.previewSidewaysTagMaxHeight = CGFloat(sidewaysTagHeight)
        result.previewTagVerticalOffset = CGFloat(tagVerticalOffset)
        result.previewTextVerticalOffset = CGFloat(textVerticalOffset)
        result.previewContentHorizontalOffset = CGFloat(contentHorizontalOffset)
        result.previewPadZeros = padZeros
        result.previewZeroTextColorRed = zeroInk.redComponent
        result.previewZeroTextColorGreen = zeroInk.greenComponent
        result.previewZeroTextColorBlue = zeroInk.blueComponent
        result.previewZeroTextOpacity = CGFloat(zeroOpacityPct / 100)
        result.previewFlipperBoxColorRed = boxInk.redComponent
        result.previewFlipperBoxColorGreen = boxInk.greenComponent
        result.previewFlipperBoxColorBlue = boxInk.blueComponent
        result.previewFlipperBoxOpacity = CGFloat(flipperBoxOpacityPct / 100)
        result.previewFlipperGradientStrength = CGFloat(flipperGradientPct / 100)
        result.previewFlipperGradientSpread = CGFloat(flipperGradientSpreadPct / 100)
        result.previewFlipperGradientFlipped = flipperGradientFlipped
        result.previewFlipUnitGap = CGFloat(flipUnitGap)
        return result
    }

    private func dial(avatar: BarIcon.Avatar, usedPcts: [Double?], elapsedPct: Double? = 73, deal: [String]?, tagGeometry: RingIcon.DealTagGeometry) -> RingIcon.Dial {
        RingIcon.Dial(
            avatar: avatar,
            showAvatar: true,
            usedPcts: usedPcts,
            brandColors: usedPcts.map { _ -> NSColor? in nil },
            elapsedPct: elapsedPct,
            remaining: nil,
            dealBesideStack: deal,
            dealBesideStyle: style,
            dealTagGeometry: tagGeometry,
            displayedUsedIndex: 0
        )
    }

    private var displayLines: [String] {
        guard singleUnit, let first = sample.lines.first, let suffix = first.last else {
            return sample.lines
        }
        let units: [Character: String] = ["d": "days", "h": "hrs", "m": "min"]
        guard let unitWord = units[suffix] else { return sample.lines }
        let value = String(first.dropLast())
        let unit = unitStyle == .short ? String(suffix) : unitWord
        return unitFirst ? [unit, value] : [value, unit]
    }

    /// Single floored value + unit for the Single + Level variant, from
    /// the sample's demo total (honours Unit first / Unit style like
    /// `displayLines` in single-unit mode).
    private func singleLevelLines() -> [String] {
        let stack = RemainingTime.dealTimeoutStack(seconds: sample.totalSeconds)
        guard stack.count == 2 else { return stack }
        let units: [Character: String] = ["d": "days", "h": "hrs", "m": "min"]
        let letter = stack[1].first ?? "m"
        let unit = unitStyle == .short ? stack[1] : (units[letter] ?? stack[1])
        return unitFirst ? [unit, stack[0]] : [stack[0], unit]
    }

    /// Unit word for `letter` in the chosen flip form (1 letter / short / full).
    private func flipUnitWord(for letter: Character) -> String {
        let key = Character(String(letter).lowercased())
        switch flipUnitStyle {
        case .letter: return String(key)
        case .short: return ["d": "day", "h": "hrs", "m": "min", "s": "sec"][key] ?? String(key)
        case .full: return ["d": "days", "h": "hours", "m": "minutes", "s": "seconds"][key] ?? String(key)
        }
    }

    /// Rewrites a line's unit in the chosen flip form: `13h` → `13hrs`,
    /// a standalone unit line `hrs` → `hours`; a bare value stays put.
    private func flipStyledLine(_ line: String) -> String {
        let digits = String(line.prefix(while: { $0.isNumber }))
        guard let letter = line.dropFirst(digits.count).first, letter.isLetter else { return line }
        return digits + flipUnitWord(for: letter)
    }

    private var renderedImage: NSImage { variantImage(geometry.renderMode) }

    /// The preview dials rendered with one tag render mode forced (all other
    /// geometry/settings shared), for the Show-all-variants stack.
    private func variantImage(_ mode: RingIcon.DealTagRenderMode, layout: RingIcon.DealTagLayout? = nil) -> NSImage {
        var tagGeometry = geometry
        tagGeometry.renderMode = mode
        if let layout { tagGeometry.previewFlipLayout = layout }
        let baseLines: [String]
        if mode == .singleLevel {
            // Single floored value; level = remainder within that unit
            // (minutes quantized to 6s steps) instead of the Level % slider.
            tagGeometry.previewSingleUnit = true
            tagGeometry.levelFraction = CGFloat(RemainingTime.dealTimeoutRemainderFraction(seconds: sample.totalSeconds))
            baseLines = singleLevelLines()
        } else {
            baseLines = displayLines
        }
        // Flip mode: the Flip unit form (letter / short / full) governs
        // every mode — two values, single-unit and Single + Level alike.
        let dealLines = flipCards ? baseLines.map(flipStyledLine) : baseLines
        let grok = dial(avatar: .grok, usedPcts: [12], elapsedPct: nil, deal: nil, tagGeometry: tagGeometry)
        let dials: [RingIcon.Dial]
        if separateDials {
            dials = [
                dial(avatar: .cursor, usedPcts: [38], deal: nil, tagGeometry: tagGeometry),
                dial(avatar: .cursor, usedPcts: [73], deal: dealLines, tagGeometry: tagGeometry),
                grok,
            ]
        } else {
            dials = [
                dial(avatar: .cursor, usedPcts: [38, 73], deal: dealLines, tagGeometry: tagGeometry),
                grok,
            ]
        }
        return RingIcon.image(
            dials: dials,
            showAvatarsBeside: false,
            showUsedPercent: showOrdinary,
            showElapsedPercent: showOrdinary,
            showRemainingBeside: false,
            ringCenter: .none,
            colorMode: .monochrome,
            foreground: darkBar ? .white : .black
        )
    }

    // MARK: - Compact control helpers

    private func sliderRow(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, _ format: String) -> some View {
        let decimals = format.contains(".2") ? 2 : format.contains(".0") ? 0 : 1
        return HStack(spacing: 6) {
            Text(title).frame(width: 88, alignment: .leading).font(.caption).lineLimit(1)
            Slider(value: value, in: range)
                .controlSize(.small)
            Text(value.wrappedValue, format: .number.precision(.fractionLength(decimals)))
                .font(.caption.monospacedDigit()).frame(width: 36, alignment: .trailing)
        }
    }

    /// Two slider rows side by side — halves the panel height.
    private func sliderPair<Left: View, Right: View>(_ left: Left, _ right: Right) -> some View {
        HStack(spacing: 14) {
            left.frame(maxWidth: .infinity)
            right.frame(maxWidth: .infinity)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            content()
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6),
                    in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
    }

    /// Inline swatches instead of `ColorPicker`: its system colour panel
    /// does not present in this Canvas preview host (same trap family as
    /// the popup pickers in Scene), while plain buttons work reliably.
    private struct ColourSwatch: Identifiable {
        let name: String
        let color: Color
        var id: String { name }
    }

    private static let colourSwatches: [ColourSwatch] = [
        ColourSwatch(name: "White", color: .white),
        ColourSwatch(name: "Black", color: .black),
        ColourSwatch(name: "Deal green", color: Color(nsColor: NSColor(srgbRed: 45 / 255, green: 184 / 255, blue: 78 / 255, alpha: 1))),
        ColourSwatch(name: "Dark green", color: Color(nsColor: NSColor(srgbRed: 24 / 255, green: 113 / 255, blue: 45 / 255, alpha: 1))),
        ColourSwatch(name: "Yellow", color: .yellow),
        ColourSwatch(name: "Red", color: .red),
        ColourSwatch(name: "Blue", color: .blue),
    ]

    private func colourRow(_ title: String, selection: Binding<Color>) -> some View {
        HStack(spacing: 8) {
            Text(title).frame(width: 88, alignment: .leading).font(.caption).lineLimit(1)
            HStack(spacing: 4) {
                ForEach(Self.colourSwatches) { swatch in
                    Button {
                        selection.wrappedValue = swatch.color
                    } label: {
                        Circle()
                            .fill(swatch.color)
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle().stroke(
                                    selection.wrappedValue == swatch.color ? Color.primary : Color.secondary.opacity(0.5),
                                    lineWidth: selection.wrappedValue == swatch.color ? 2 : 1
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name)
                }
            }
        }
        .font(.caption)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            // Controls, left: independently scrollable; the preview column
            // (right, outside this ScrollView) stays put while it scrolls.
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 8) {
                section("Scene") {
                    // Segmented, not the default popup style: presenting a popup menu
                    // traps in this LSUIElement app's preview host (NSPopupMenuWindow).
                    Picker("Style", selection: $style) {
                        Text("Show timeout").tag(RingIcon.DealBesideStyle.text)
                        Text("Show tag + two values").tag(RingIcon.DealBesideStyle.verticalTag)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    Picker("Sample", selection: $sample) {
                        ForEach(Sample.allCases, id: \.self) { Text($0.shortLabel).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    HStack(spacing: 14) {
                        Toggle("Separate dials", isOn: $separateDials)
                        Toggle("Dark bar", isOn: $darkBar)
                        Toggle("Readings", isOn: $showOrdinary)
                    }
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                section("Tag fill") {
                    Picker("Tag render", selection: $renderMode) {
                        Text("Solid").tag(RingIcon.DealTagRenderMode.solid)
                        Text("Contour").tag(RingIcon.DealTagRenderMode.contour)
                        Text("Level").tag(RingIcon.DealTagRenderMode.level)
                        Text("Single + Level").tag(RingIcon.DealTagRenderMode.singleLevel)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(showAllVariants || showLayoutVariants)
                    Toggle("Show all variants", isOn: $showAllVariants)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    // Mode-specific controls stay visible for every variant
                    // (greyed when they cannot affect the single shown
                    // variant). With Show all variants they all apply to
                    // the stacked previews — Level % included, so the Level
                    // variant there can be drained while comparing.
                    Picker("Contour text", selection: $contourTextUsesTagColor) {
                        Text("Tag colour").tag(true)
                        Text("White").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(!showAllVariants && renderMode != .contour)
                    sliderRow("Level %", $levelPct, 0...100, "%.0f")
                        .disabled(!showAllVariants && renderMode != .level)
                    sliderRow("Contour width", $contourWidth, 0.25...2.5, "%.2f")
                        .disabled(!showAllVariants && renderMode == .solid)
                    colourRow("Tag colour", selection: $tagColor)
                    Toggle("Darker tag", isOn: $tagDarker)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    sliderRow("Tag opacity %", $tagOpacityPct, 0...100, "%.0f")
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)

                section("Tag text") {
                    HStack(spacing: 14) {
                        Toggle("One number and unit", isOn: $singleUnit)
                        Toggle("Unit first", isOn: $unitFirst)
                            .disabled(!singleUnit)
                        Toggle("Emphasize first number", isOn: $emphasizeFirstNumber)
                            .disabled(singleUnit)
                    }
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    Picker("Unit style", selection: $unitStyle) {
                        ForEach(UnitStyle.allCases, id: \.self) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    // In flip mode the Flip unit picker below governs instead.
                    .disabled(!singleUnit || flipCards)
                    Picker("Text alignment", selection: $textAlignment) {
                        Text("Left").tag(RingIcon.DealTagTextAlignment.left)
                        Text("Centre").tag(RingIcon.DealTagTextAlignment.centre)
                        Text("Right").tag(RingIcon.DealTagTextAlignment.right)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    Toggle("Match quota/elapsed rows", isOn: $matchReadingRows)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    sliderPair(
                        sliderRow("Number size", $fontSize, 7...20, "%.1f"),
                        sliderRow("Line 2 size", $secondLineSize, 5...14, "%.1f")
                            .disabled(singleUnit || !emphasizeFirstNumber || flipCards)
                    )
                    sliderPair(
                        sliderRow("Unit size", $unitFontSize, 5...14, "%.1f")
                            .disabled(!singleUnit && !emphasizeFirstNumber && !flipCards),
                        sliderRow("First letter", $unitFirstSize, 5...14, "%.1f")
                            .disabled(!singleUnit || unitStyle != .mixed || flipCards)
                    )
                    sliderPair(
                        sliderRow("Line spacing", $lineSpacing, 5...12, "%.1f")
                            .disabled(matchReadingRows),
                        sliderRow("Text opacity %", $textOpacityPct, 0...100, "%.0f")
                    )
                    sliderPair(
                        sliderRow("Value squeeze %", $valueSqueezePct, 50...110, "%.0f"),
                        sliderRow("Unit squeeze %", $unitSqueezePct, 50...110, "%.0f")
                            .disabled(!singleUnit)
                    )
                    sliderPair(
                        sliderRow("Value kern", $valueKern, -1.5...1.5, "%.2f"),
                        sliderRow("Unit kern", $unitKern, -1.5...1.5, "%.2f")
                            .disabled(!singleUnit)
                    )
                    sliderRow("Unit opacity %", $unitTextOpacityPct, 0...100, "%.0f")
                        // Tag-coloured contour text overrides the picked unit ink too.
                        .disabled(renderMode == .contour && contourTextUsesTagColor)
                    colourRow("Text colour", selection: $textColor)
                    // Tag-coloured contour text overrides the picked colour.
                    .disabled(renderMode == .contour && contourTextUsesTagColor)
                    Toggle("Lighter text", isOn: $textLighter)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .disabled(renderMode == .contour && contourTextUsesTagColor)
                    colourRow("Unit colour", selection: $unitTextColor)
                    .disabled(renderMode == .contour && contourTextUsesTagColor)

                    Text("Flip cards").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 14) {
                        Toggle("Flip cards", isOn: $flipCards)
                        Toggle("Flip box gradient", isOn: $flipperGradientFlipped)
                            .disabled(!flipCards)
                        Toggle("Pad zeros", isOn: $padZeros)
                        Toggle("Compare layouts", isOn: $showLayoutVariants)
                    }
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    Picker("Tag layout", selection: $flipLayout) {
                        Text("Upright").tag(RingIcon.DealTagLayout.upright)
                        Text("Apex ←").tag(RingIcon.DealTagLayout.apexLeft)
                        Text("Apex →").tag(RingIcon.DealTagLayout.apexRight)
                        Text("Motif + values").tag(RingIcon.DealTagLayout.motifLeft)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(showLayoutVariants)
                    Picker("Flip unit", selection: $flipUnitStyle) {
                        ForEach(FlipUnitStyle.allCases, id: \.self) { form in
                            Text(form.rawValue).tag(form)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(!flipCards)
                    sliderRow("Value gap", $flipSegmentGap, 0...16, "%.1f")
                        .disabled(!flipCards)
                    sliderRow("Sideways tag height", $sidewaysTagHeight, 9...20.5, "%.1f")
                        .disabled(!flipCards)
                    sliderRow("Zero opacity %", $zeroOpacityPct, 0...100, "%.0f")
                        .disabled(!padZeros)
                    colourRow("Zero colour", selection: $zeroTextColor)
                    .disabled(!padZeros || (renderMode == .contour && contourTextUsesTagColor))
                    colourRow("Flipper box colour", selection: $flipperBoxColor)
                    .disabled(!flipCards)
                    sliderRow("Flipper box opacity %", $flipperBoxOpacityPct, 0...100, "%.0f")
                        .disabled(!flipCards)
                    sliderRow("Box gradient %", $flipperGradientPct, 0...100, "%.0f")
                        .disabled(!flipCards)
                    sliderRow("Box gradient spread %", $flipperGradientSpreadPct, 5...50, "%.0f")
                        .disabled(!flipCards)
                    sliderRow("Value–unit gap", $flipUnitGap, 0...6, "%.1f")
                        .disabled(!flipCards)
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)

                section("Layout") {
                    sliderPair(
                        sliderRow("Tag width", $widthAdjustment, -6...6, "%.1f"),
                        sliderRow("Side padding", $sidePadding, 0...4, "%.1f")
                    )
                    sliderPair(
                        sliderRow("Min width", $minWidth, 8...24, "%.1f"),
                        sliderRow("Lift", $lift, 0...4, "%.1f")
                    )
                    sliderPair(
                        sliderRow("Bottom inset", $bottomInset, 0...6, "%.1f"),
                        sliderRow("Extra text raise", $extraTextRaise, -2...4, "%.1f")
                            .disabled(matchReadingRows)
                    )
                    sliderPair(
                        sliderRow("Tag vertical", $tagVerticalOffset, -5...5, "%.1f"),
                        sliderRow("Text vertical", $textVerticalOffset, -6...6, "%.1f")
                    )
                    sliderRow("Content horizontal", $contentHorizontalOffset, -15...15, "%.1f")
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)

                section("Shape & back tag") {
                    sliderPair(
                        sliderRow("Apex angle °", $apexDegrees, 80...140, "%.0f"),
                        sliderRow("Corner radius", $cornerRadius, 0...6, "%.1f")
                    )
                    sliderPair(
                        sliderRow("Hole scale", $holeScale, 0...1.6, "%.2f"),
                        sliderRow("Back tag angle °", $backAngle, -20...20, "%.0f")
                    )
                    sliderRow("Back tag shade", $backShade, 0...0.8, "%.2f")
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)
                }
                .frame(width: 540, alignment: .leading)
                .padding(.bottom, 4)
            }
            .frame(width: 540, height: 620, alignment: .topLeading)

            // Rendered tag, right.
            VStack(alignment: .leading, spacing: 8) {
                Text("Preview").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if showLayoutVariants {
                    ForEach(RingIcon.DealTagLayout.allCases, id: \.self) { layout in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(layoutLabel(layout)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            previewBlock(image: variantImage(renderMode, layout: layout))
                        }
                    }
                } else if showAllVariants {
                    ForEach(RingIcon.DealTagRenderMode.allCases, id: \.self) { mode in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(modeLabel(mode)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            previewBlock(image: variantImage(mode))
                        }
                    }
                } else {
                    previewBlock(image: renderedImage)
                }
            }
            .frame(width: 560, alignment: .leading)
        }
        .padding(12)
        .frame(width: 1144)
    }

    private func layoutLabel(_ layout: RingIcon.DealTagLayout) -> String {
        switch layout {
        case .upright: return "Upright"
        case .apexLeft: return "Sideways · apex left"
        case .apexRight: return "Sideways · apex right"
        case .motifLeft: return "Motif + values"
        }
    }

    private func modeLabel(_ mode: RingIcon.DealTagRenderMode) -> String {
        switch mode {
        case .solid: return "Solid"
        case .contour: return "Contour"
        case .level: return "Level"
        case .singleLevel: return "Single + Level"
        }
    }

    /// One preview block: true-size row + magnified 4×, on the bar colour.
    private func previewBlock(image: NSImage) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text("True size (22pt row)").font(.caption).foregroundStyle(.secondary)
                row(preview: Image(nsImage: image))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Magnified 4× (exact)").font(.caption).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    Image(nsImage: image).resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: image.size.width * 4, height: image.size.height * 4)
                }
                .frame(height: image.size.height * 4)
            }
        }
        .padding(10)
        .frame(width: 560, alignment: .leading)
        .background(darkBar ? Color.black : Color.white, in: RoundedRectangle(cornerRadius: 10))
    }

    private func row(preview: some View) -> some View {
        HStack {
            preview
            Spacer(minLength: 0)
        }
    }
}

#Preview("Deal tag tweaks") {
    DealTagPreviewView()
}
#endif
