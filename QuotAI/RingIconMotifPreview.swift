#if DEBUG

import QuotAICore
import SwiftUI

/// Focused Xcode preview for the motif deal-tag variant: a small tilted
/// price-tag motif (with its fanned back copy) beside plain quota-style
/// values. Open this file and show the Canvas: controls on the left,
/// rendered tag on the right. Controls restyle the real `RingIcon.image`
/// output live; defaults are the tuned motif look. Copy chosen values
/// back into `Metrics` / `DealTagGeometry.default` to lock a look in.
struct DealTagMotifPreviewView: View {
    /// Unit label form under flip-card values: 1 letter, short or full word.
    private enum FlipUnitStyle: String, CaseIterable {
        case letter = "Letter"
        case short = "Short"
        case full = "Full"
    }

    // Layout (main)
    @State private var style: RingIcon.DealBesideStyle = .verticalTag
    @State private var topValueText = "8d"
    @State private var bottomValueText = "13h"
    @State private var singleUnit = false
    @State private var unitFirst = false
    @State private var separateDials = false
    @State private var darkBar = true
    @State private var showOrdinary = true
    @State private var tagVerticalOffset: Double = -0.5
    @State private var textVerticalOffset: Double = -0.2
    @State private var contentHorizontalOffset: Double = 1.5
    @State private var motifGap: Double = 0
    @State private var copiedSettings = false

    // Tag fill
    @State private var renderMode: RingIcon.DealTagRenderMode = .solid
    @State private var contourTextUsesTagColor = false
    @State private var levelPct: Double = 100
    @State private var contourWidth: Double = 0.8
    @State private var tagColor = Color(nsColor: NSColor(srgbRed: 45 / 255, green: 184 / 255, blue: 78 / 255, alpha: 1))
    @State private var tagDarker = false
    @State private var tagOpacityPct: Double = 100

    // Tag shape & back tag
    @State private var apexDegrees: Double = 109.5
    @State private var cornerRadius: Double = 2
    @State private var holeScale: Double = Double(RingIcon.DealTagGeometry.default.holeScale)
    @State private var backAngle: Double = -8
    @State private var backShade: Double = Double(RingIcon.DealTagGeometry.default.backTagShade)
    @State private var motifWidth: Double = 9
    @State private var motifHeight: Double = 22
    @State private var motifOverallRotation: Double = 12.2
    @State private var motifTagText = "FREE"
    @State private var motifTagTextSize: Double = 8
    @State private var motifTagTextKern: Double = -1.0
    @State private var motifTagTextColor = Color(nsColor: NSColor(srgbRed: 12 / 255, green: 57 / 255, blue: 23 / 255, alpha: 1))

    // Top line (digit row)
    @State private var matchReadingRows = false
    @State private var motifDigitSize: Double = 10
    @State private var motifDigitWeight: RingIcon.MotifUnitWeight = .light
    @State private var textColor = Color.white
    @State private var textOpacityPct: Double = 100
    @State private var textLighter = false
    @State private var valueKern: Double = -0.75
    @State private var padZeros = true
    @State private var zeroOpacityPct: Double = 49.8
    @State private var zeroTextColor = Color.white
    @State private var motifColon = false
    @State private var motifColonGap: Double = 0
    @State private var flipSegmentGap: Double = 0.0

    // Bottom line (unit row)
    @State private var flipUnitStyle: FlipUnitStyle = .short
    @State private var unitFontSize: Double = 8
    @State private var motifUnitWeight: RingIcon.MotifUnitWeight = .regular
    @State private var motifUnitColor = Color(nsColor: NSColor(srgbRed: 45 / 255, green: 184 / 255, blue: 78 / 255, alpha: 1))
    @State private var motifUnitFirstLetterColor = Color(nsColor: NSColor(srgbRed: 45 / 255, green: 184 / 255, blue: 78 / 255, alpha: 1))
    @State private var unitKern: Double = -0.5
    @State private var unitTextOpacityPct: Double = 50
    @State private var unitFirstLetterOpacityPct: Double = 100
    @State private var flipUnitGap: Double = 0

    private var geometry: RingIcon.DealTagGeometry {
        let ink = NSColor(tagColor).usingColorSpace(.sRGB) ?? NSColor(tagColor)
        // Shade toggles: blend the picked colours before they reach the tag
        // (35% toward black for the tag, toward white for the text).
        let tagInk = tagDarker ? (ink.blended(withFraction: 0.35, of: .black) ?? ink) : ink
        let pickedTextInk = NSColor(textColor).usingColorSpace(.sRGB) ?? NSColor(textColor)
        let textInk = textLighter ? (pickedTextInk.blended(withFraction: 0.35, of: .white) ?? pickedTextInk) : pickedTextInk
        let zeroInk = NSColor(zeroTextColor).usingColorSpace(.sRGB) ?? NSColor(zeroTextColor)
        let motifUnitInk = NSColor(motifUnitColor).usingColorSpace(.sRGB) ?? NSColor(motifUnitColor)
        let motifUnitFirstLetterInk = NSColor(motifUnitFirstLetterColor).usingColorSpace(.sRGB) ?? NSColor(motifUnitFirstLetterColor)
        let motifTagTextInk = NSColor(motifTagTextColor).usingColorSpace(.sRGB) ?? NSColor(motifTagTextColor)
        // Upright-tag dimensions the motif variant ignores stay at their
        // shipped defaults; only motif-relevant knobs are wired below.
        var result = RingIcon.DealTagGeometry(
            sidePadding: RingIcon.DealTagGeometry.default.sidePadding,
            minWidth: 8,
            lift: 1.7,
            apexDegrees: CGFloat(apexDegrees),
            fontSize: 10,
            extraTextRaise: 0,
            holeScale: CGFloat(holeScale),
            bottomInset: 0,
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
        result.previewMatchReadingRows = matchReadingRows
        result.previewSingleUnit = singleUnit
        result.previewUnitFirst = unitFirst
        result.previewUnitFontSize = CGFloat(unitFontSize)
        result.previewValueExtraKern = CGFloat(valueKern)
        result.previewUnitExtraKern = CGFloat(unitKern)
        result.previewTextOpacity = CGFloat(textOpacityPct / 100)
        result.previewTagOpacity = CGFloat(tagOpacityPct / 100)
        result.previewTextColorRed = textInk.redComponent
        result.previewTextColorGreen = textInk.greenComponent
        result.previewTextColorBlue = textInk.blueComponent
        result.previewUnitTextOpacity = CGFloat(unitTextOpacityPct / 100)
        result.previewContourWidth = CGFloat(contourWidth)
        result.previewFlipCards = false
        result.previewMotifPlainValues = true
        result.previewMotifStackedRows = true
        result.previewMotifShortUnits = flipUnitStyle == .short
        result.previewFlipLayout = .motifLeft
        result.previewFlipSegmentGap = CGFloat(flipSegmentGap)
        result.previewTagVerticalOffset = CGFloat(tagVerticalOffset)
        result.previewTextVerticalOffset = CGFloat(textVerticalOffset)
        result.previewContentHorizontalOffset = CGFloat(contentHorizontalOffset)
        result.previewPadZeros = padZeros
        result.previewZeroTextColorRed = zeroInk.redComponent
        result.previewZeroTextColorGreen = zeroInk.greenComponent
        result.previewZeroTextColorBlue = zeroInk.blueComponent
        result.previewZeroTextOpacity = CGFloat(zeroOpacityPct / 100)
        result.previewFlipUnitGap = CGFloat(flipUnitGap)
        result.previewMotifGap = CGFloat(motifGap)
        result.previewMotifWidth = CGFloat(motifWidth)
        result.previewMotifHeight = CGFloat(motifHeight)
        result.previewMotifOverallRotation = CGFloat(motifOverallRotation)
        result.previewMotifUnitWeight = motifUnitWeight
        result.previewMotifUnitColorRed = motifUnitInk.redComponent
        result.previewMotifUnitColorGreen = motifUnitInk.greenComponent
        result.previewMotifUnitColorBlue = motifUnitInk.blueComponent
        result.previewMotifUnitFirstLetterColorRed = motifUnitFirstLetterInk.redComponent
        result.previewMotifUnitFirstLetterColorGreen = motifUnitFirstLetterInk.greenComponent
        result.previewMotifUnitFirstLetterColorBlue = motifUnitFirstLetterInk.blueComponent
        result.previewMotifUnitFirstLetterOpacity = CGFloat(unitFirstLetterOpacityPct / 100)
        result.previewMotifTagText = motifTagText
        result.previewMotifTagTextSize = CGFloat(motifTagTextSize)
        result.previewMotifTagTextKern = CGFloat(motifTagTextKern)
        result.previewMotifTagTextColorRed = motifTagTextInk.redComponent
        result.previewMotifTagTextColorGreen = motifTagTextInk.greenComponent
        result.previewMotifTagTextColorBlue = motifTagTextInk.blueComponent
        result.previewMotifColon = motifColon
        result.previewMotifColonGap = CGFloat(motifColonGap)
        result.previewMotifDigitSize = CGFloat(motifDigitSize)
        result.previewMotifDigitWeight = motifDigitWeight
        return result
    }

    /// Copies every control value to the clipboard as `name = value`
    /// lines, so the exact tuned config can be pasted into chat.
    private func copySettings() {
        func hex(_ colour: Color) -> String {
            let ns = NSColor(colour).usingColorSpace(.sRGB) ?? NSColor(colour)
            return String(format: "#%02X%02X%02X",
                          Int(round(ns.redComponent * 255)),
                          Int(round(ns.greenComponent * 255)),
                          Int(round(ns.blueComponent * 255)))
        }
        func f1(_ v: Double) -> String { String(format: "%.1f", v) }
        func f2(_ v: Double) -> String { String(format: "%.2f", v) }
        let lines = [
            "QuotAI motif preview settings",
            "style = \(style.rawValue)",
            "topValueText = \(topValueText)",
            "bottomValueText = \(bottomValueText)",
            "singleUnit = \(singleUnit)",
            "unitFirst = \(unitFirst)",
            "separateDials = \(separateDials)",
            "darkBar = \(darkBar)",
            "showOrdinary = \(showOrdinary)",
            "tagVerticalOffset = \(f1(tagVerticalOffset))",
            "textVerticalOffset = \(f1(textVerticalOffset))",
            "contentHorizontalOffset = \(f1(contentHorizontalOffset))",
            "motifGap = \(f1(motifGap))",
            "renderMode = \(renderMode.rawValue)",
            "contourTextUsesTagColor = \(contourTextUsesTagColor)",
            "levelPct = \(f1(levelPct))",
            "contourWidth = \(f2(contourWidth))",
            "tagColor = \(hex(tagColor))",
            "tagDarker = \(tagDarker)",
            "tagOpacityPct = \(f1(tagOpacityPct))",
            "apexDegrees = \(f1(apexDegrees))",
            "cornerRadius = \(f1(cornerRadius))",
            "holeScale = \(f2(holeScale))",
            "backAngle = \(f1(backAngle))",
            "backShade = \(f2(backShade))",
            "motifWidth = \(f1(motifWidth))",
            "motifHeight = \(f1(motifHeight))",
            "motifOverallRotation = \(f1(motifOverallRotation))",
            "motifTagText = \(motifTagText)",
            "motifTagTextSize = \(f1(motifTagTextSize))",
            "motifTagTextKern = \(f1(motifTagTextKern))",
            "motifTagTextColor = \(hex(motifTagTextColor))",
            "matchReadingRows = \(matchReadingRows)",
            "motifDigitSize = \(f1(motifDigitSize))",
            "motifDigitWeight = \(motifDigitWeight.rawValue)",
            "textColor = \(hex(textColor))",
            "textOpacityPct = \(f1(textOpacityPct))",
            "textLighter = \(textLighter)",
            "valueKern = \(f2(valueKern))",
            "padZeros = \(padZeros)",
            "zeroOpacityPct = \(f1(zeroOpacityPct))",
            "zeroTextColor = \(hex(zeroTextColor))",
            "motifColon = \(motifColon)",
            "motifColonGap = \(f1(motifColonGap))",
            "flipSegmentGap = \(f1(flipSegmentGap))",
            "flipUnitStyle = \(flipUnitStyle.rawValue)",
            "unitFontSize = \(f1(unitFontSize))",
            "motifUnitWeight = \(motifUnitWeight.rawValue)",
            "motifUnitColor = \(hex(motifUnitColor))",
            "motifUnitFirstLetterColor = \(hex(motifUnitFirstLetterColor))",
            "unitKern = \(f2(unitKern))",
            "unitTextOpacityPct = \(f1(unitTextOpacityPct))",
            "unitFirstLetterOpacityPct = \(f1(unitFirstLetterOpacityPct))",
            "flipUnitGap = \(f1(flipUnitGap))",
        ]
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        copiedSettings = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedSettings = false }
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

    /// The editable value texts, trimmed, empties dropped.
    private var fieldLines: [String] {
        [topValueText, bottomValueText]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Demo total behind the value texts, for the Single + Level variant:
    /// each field's number × its unit letter (`4d` + `13h` → 4d 13h).
    private var fieldTotalSeconds: TimeInterval {
        let multipliers: [Character: TimeInterval] = ["d": 86_400, "h": 3_600, "m": 60, "s": 1]
        return fieldLines.reduce(0) { total, field in
            let digits = String(field.prefix(while: { $0.isNumber }))
            guard let value = Double(digits),
                  let letter = field.dropFirst(digits.count).first,
                  let multiplier = multipliers[Character(String(letter).lowercased())]
            else { return total }
            return total + value * multiplier
        }
    }

    private var displayLines: [String] {
        let fields = fieldLines
        guard singleUnit, let first = fields.first else { return fields }
        let digits = String(first.prefix(while: { $0.isNumber }))
        let unit = String(first.dropFirst(digits.count))
        guard !digits.isEmpty, !unit.isEmpty else { return fields }
        return unitFirst ? [unit, digits] : [digits, unit]
    }

    /// Single floored value + unit for the Single + Level variant, from
    /// the value texts' demo total (honours Unit first like
    /// `displayLines` in single-unit mode).
    private func singleLevelLines() -> [String] {
        let stack = RemainingTime.dealTimeoutStack(seconds: fieldTotalSeconds)
        guard stack.count == 2 else { return stack }
        return unitFirst ? [stack[1], stack[0]] : stack
    }

    /// Unit word for `letter` in the chosen flip form (1 letter / short / full).
    private func flipUnitWord(for letter: Character) -> String {
        let key = Character(String(letter).lowercased())
        switch flipUnitStyle {
        case .letter: return String(key)
        case .short: return ["d": "day", "h": "hr", "m": "min", "s": "sec"][key] ?? String(key)
        case .full: return ["d": "days", "h": "hours", "m": "minutes", "s": "seconds"][key] ?? String(key)
        }
    }

    /// Rewrites a line's unit in the chosen flip form: `13h` → `13hr`,
    /// a standalone unit line `hr` → `hours`; a bare value stays put.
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
            tagGeometry.levelFraction = CGFloat(RemainingTime.dealTimeoutRemainderFraction(seconds: fieldTotalSeconds))
            baseLines = singleLevelLines()
        } else {
            baseLines = displayLines
        }
        // Flip mode: the Flip unit form (letter / short / full) governs
        // every mode — two values, single-unit and Single + Level alike.
        let dealLines = baseLines.map(flipStyledLine)
        let grok = dial(avatar: .grok, usedPcts: [12], elapsedPct: nil, deal: nil, tagGeometry: tagGeometry)
        let dials: [RingIcon.Dial]
        let deal: [String]? = dealLines.isEmpty ? nil : dealLines
        if separateDials {
            dials = [
                dial(avatar: .cursor, usedPcts: [38], deal: nil, tagGeometry: tagGeometry),
                dial(avatar: .cursor, usedPcts: [73], deal: deal, tagGeometry: tagGeometry),
                grok,
            ]
        } else {
            dials = [
                dial(avatar: .cursor, usedPcts: [38, 73], deal: deal, tagGeometry: tagGeometry),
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

    private func textFieldRow(_ title: String, _ value: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Text(title).frame(width: 88, alignment: .leading).font(.caption).lineLimit(1)
            TextField(title, text: value)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .font(.caption)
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
                HStack(spacing: 8) {
                    Button(copiedSettings ? "Copied" : "Copy settings") { copySettings() }
                        .controlSize(.small)
                    if copiedSettings {
                        Text("Paste anywhere to share the exact config").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                section("Layout (main)") {
                    // Segmented, not the default popup style: presenting a popup menu
                    // traps in this LSUIElement app's preview host (NSPopupMenuWindow).
                    Picker("Style", selection: $style) {
                        Text("Show timeout").tag(RingIcon.DealBesideStyle.text)
                        Text("Show tag + two values").tag(RingIcon.DealBesideStyle.verticalTag)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    textFieldRow("Top value", $topValueText)
                    textFieldRow("Bottom value", $bottomValueText)
                    HStack(spacing: 14) {
                        Toggle("Separate dials", isOn: $separateDials)
                        Toggle("Dark bar", isOn: $darkBar)
                        Toggle("Readings", isOn: $showOrdinary)
                    }
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    HStack(spacing: 14) {
                        Toggle("One number and unit", isOn: $singleUnit)
                        Toggle("Unit first", isOn: $unitFirst)
                            .disabled(!singleUnit)
                    }
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    sliderPair(
                        sliderRow("Tag vertical", $tagVerticalOffset, -5...5, "%.1f"),
                        sliderRow("Text vertical", $textVerticalOffset, -6...6, "%.1f")
                    )
                    sliderRow("Content horizontal", $contentHorizontalOffset, -15...15, "%.1f")
                    sliderRow("Motif gap", $motifGap, 0...12, "%.1f")
                }

                section("Tag") {
                    Picker("Tag render", selection: $renderMode) {
                        Text("Solid").tag(RingIcon.DealTagRenderMode.solid)
                        Text("Contour").tag(RingIcon.DealTagRenderMode.contour)
                        Text("Level").tag(RingIcon.DealTagRenderMode.level)
                        Text("Single + Level").tag(RingIcon.DealTagRenderMode.singleLevel)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    // Mode-specific controls stay visible (greyed when
                    // they cannot affect the selected render mode).
                    Picker("Contour text", selection: $contourTextUsesTagColor) {
                        Text("Tag colour").tag(true)
                        Text("White").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(renderMode != .contour)
                    sliderRow("Level %", $levelPct, 0...100, "%.0f")
                        .disabled(renderMode != .level)
                    sliderRow("Contour width", $contourWidth, 0.25...2.5, "%.2f")
                        .disabled(renderMode == .solid)
                    colourRow("Tag colour", selection: $tagColor)
                    Toggle("Darker tag", isOn: $tagDarker)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    sliderRow("Tag opacity %", $tagOpacityPct, 0...100, "%.0f")
                    sliderPair(
                        sliderRow("Apex angle °", $apexDegrees, 80...140, "%.0f"),
                        sliderRow("Corner radius", $cornerRadius, 0...6, "%.1f")
                    )
                    sliderPair(
                        sliderRow("Hole scale", $holeScale, 0...1.6, "%.2f"),
                        sliderRow("Back tag angle °", $backAngle, -20...20, "%.0f")
                    )
                    sliderRow("Back tag shade", $backShade, 0...0.8, "%.2f")
                    sliderPair(
                        sliderRow("Tag width", $motifWidth, 7...20, "%.1f"),
                        sliderRow("Tag height", $motifHeight, 12...30, "%.1f")
                    )
                    sliderRow("Overall rotation °", $motifOverallRotation, -30...30, "%.0f")
                    textFieldRow("Print", $motifTagText)
                    colourRow("Print colour", selection: $motifTagTextColor)
                    sliderPair(
                        sliderRow("Print size", $motifTagTextSize, 3...14, "%.1f"),
                        sliderRow("Print tracking", $motifTagTextKern, -2...1, "%.1f")
                    )
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)

                section("Top line") {
                    Toggle("Match quota used", isOn: $matchReadingRows)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    sliderRow("Digit size", $motifDigitSize, 3...20, "%.1f")
                        .disabled(matchReadingRows)
                    Picker("Digit weight", selection: $motifDigitWeight) {
                        ForEach(RingIcon.MotifUnitWeight.allCases, id: \.self) { weight in
                            Text(weight.rawValue).tag(weight)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(matchReadingRows)
                    colourRow("Text colour", selection: $textColor)
                    // Tag-coloured contour text overrides the picked colour.
                    .disabled(renderMode == .contour && contourTextUsesTagColor)
                    sliderRow("Text opacity %", $textOpacityPct, 0...100, "%.0f")
                    Toggle("Lighter text", isOn: $textLighter)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .disabled(renderMode == .contour && contourTextUsesTagColor)
                    sliderRow("Digit kern", $valueKern, -1.5...1.5, "%.2f")
                        .disabled(matchReadingRows)
                    Toggle("Pad zeros", isOn: $padZeros)
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    sliderRow("Zero opacity %", $zeroOpacityPct, 0...100, "%.0f")
                        .disabled(!padZeros)
                    colourRow("Zero colour", selection: $zeroTextColor)
                    .disabled(!padZeros || (renderMode == .contour && contourTextUsesTagColor))
                    Toggle("Colon between values", isOn: $motifColon)
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    sliderRow("Colon gap", $motifColonGap, 0...8, "%.1f")
                        .disabled(!motifColon)
                    sliderRow("Value gap", $flipSegmentGap, 0...16, "%.1f")
                }
                .disabled(style != .verticalTag)
                .opacity(style == .verticalTag ? 1 : 0.45)

                section("Bottom line") {
                    Picker("Flip unit", selection: $flipUnitStyle) {
                        ForEach(FlipUnitStyle.allCases, id: \.self) { form in
                            Text(form.rawValue).tag(form)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    sliderRow("Unit size", $unitFontSize, 5...14, "%.1f")
                    Picker("Unit weight", selection: $motifUnitWeight) {
                        ForEach(RingIcon.MotifUnitWeight.allCases, id: \.self) { weight in
                            Text(weight.rawValue).tag(weight)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    colourRow("Unit colour", selection: $motifUnitColor)
                    sliderRow("Unit opacity %", $unitTextOpacityPct, 0...100, "%.0f")
                    colourRow("First letter colour", selection: $motifUnitFirstLetterColor)
                    sliderRow("First letter opacity %", $unitFirstLetterOpacityPct, 0...100, "%.0f")
                    sliderRow("Unit kern", $unitKern, -1.5...1.5, "%.2f")
                    sliderRow("Value–unit gap", $flipUnitGap, 0...6, "%.1f")
                        .disabled(matchReadingRows)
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
                previewBlock(image: renderedImage)
            }
            .frame(width: 560, alignment: .leading)
        }
        .padding(12)
        .frame(width: 1144)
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

#Preview("Deal tag motif (plain values)") {
    DealTagMotifPreviewView()
}
#endif
