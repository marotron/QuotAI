import AppKit
import QuotAICore

/// Single-row menu-bar ring dials (22 pt).
enum RingIcon {
    static let imageEdgePadding: CGFloat = 2
    static let dialSpacing: CGFloat = 3
    struct Reading {
        static let quotaRemainingKey = "ringQuotaShowsRemaining"
        static let timeRemainingKey = "ringTimeShowsRemaining"
        static let codexSplitKey = "codexSplitMenuBarRing"
        static let codexExpandIdleKey = "codexSplitExpandIdleWeeklyRing"

        var quotaRemaining = false
        var timeRemaining = false
    }

    /// How the deal timeout column renders beside the Cursor dials.
    /// Settings → Display → Deal countdown (persisted via `@AppStorage`).
    enum DealBesideStyle: String, CaseIterable, Hashable {
        /// Timeout only: deal-green text at the canonical beside size, no tag
        /// (the original rendering; stored raw value kept for compatibility).
        case text
        /// Motif tag only beside the dial, no timeout values.
        case tagOnly
        /// Motif tag beside one floored timeout value (`8 DAY`).
        case tagOneValue
        /// Motif tag beside two stacked timeout rows (`08 D` over `13 H`);
        /// the shipped motif look (stored raw value kept for compatibility).
        case verticalTag

        static let storageKey = "dealBesideStyle"

        /// Whether a tag motif renders beside the dial (all but `.text`).
        var showsTag: Bool { self != .text }
    }

    /// How an exhausted Codex ≈5-hour window renders in Rings.
    /// Settings → Display → Codex → 5-hour wait motif (persisted via `@AppStorage`).
    enum WaitMotifStyle: String, CaseIterable, Hashable {
        /// Tall glass mug (sinking coffee, fading steam) + beside stacked countdown.
        case mugCountdown
        /// Mug only; no beside countdown.
        case mugOnly
        /// No motif: the ordinary exhausted dial with its normal readings.
        case ordinaryDial

        static let storageKey = "codexWaitMotifStyle"

        /// Whether the wait-motif mug replaces the dial face.
        var showsMotif: Bool { self != .ordinaryDial }
    }

    /// How the vertical tag is painted. Solid is the shipped look; contour,
    /// level and single+level are preview experiments (no Settings picker
    /// yet). Single+level paints as level; its single floored value and
    /// remainder fraction are set up by the caller (see the preview).
    enum DealTagRenderMode: String, CaseIterable, Hashable {
        case solid
        case contour
        case level
        case singleLevel
    }

    /// Horizontal alignment of the vertical tag's text lines within the tag:
    /// centre is the shipped look, left matches the ordinary beside readings
    /// (both lines start at the column edge), right matches the lockout stack.
    enum DealTagTextAlignment: String, CaseIterable, Hashable {
        case left
        case centre
        case right
    }

    /// Flip-calendar trial layouts for the vertical tag (preview only):
    /// the price tag rotated 90° so its two values sit side by side
    /// (apex left or right), or no enclosing tag at all — a small tilted
    /// tag motif on the left with the values on its right.
    enum DealTagLayout: String, CaseIterable, Hashable {
        case upright
        case apexLeft
        case apexRight
        case motifLeft
    }

    /// Weight choices for the motif plain-values unit caps (preview trial).
    enum MotifUnitWeight: String, CaseIterable, Hashable {
        case thin = "Thin"
        case light = "Light"
        case regular = "Regular"
        case medium = "Medium"

        var nsFontWeight: NSFont.Weight {
            switch self {
            case .thin: return .thin
            case .light: return .light
            case .regular: return .regular
            case .medium: return .medium
            }
        }
    }

    /// Vertical-tag geometry knobs. Defaults mirror `Metrics` (the shipped look);
    /// the Xcode preview (`RingIconPreview.swift`) overrides these to tweak live.
    struct DealTagGeometry: Equatable {
        var previewEmphasizeFirstNumber = false
        var previewLineSpacing: CGFloat = 9
        /// Snap tag line centres to the beside quota/elapsed readings'
        /// centres (`midY ± dualLineOffset`), ignoring line spacing and
        /// text raise.
        var previewMatchReadingRows = false
        var previewSingleUnit = false
        var previewUnitFontSize: CGFloat = 8
        var previewUnitFirstFontSize: CGFloat = 8
        var previewWidthAdjustment: CGFloat = 0
        /// Single-unit mode only: unit line above the value line (instead of
        /// value above unit). The unit/value font roles follow the lines.
        var previewUnitFirst = false
        /// Horizontal squeeze per line role: 1 = natural width, <1 narrows
        /// the glyphs and the gaps between them (tag width follows).
        var previewValueHorizontalScale: CGFloat = 1
        var previewUnitHorizontalScale: CGFloat = 1
        /// Extra kern (pt added between characters, on top of the usual
        /// tracking) per line role; 0 = shipped spacing.
        var previewValueExtraKern: CGFloat = 0
        var previewUnitExtraKern: CGFloat = 0
        /// Tag text ink (sRGB, default white = shipped look) and its opacity.
        var previewTextColorRed: CGFloat = 1
        var previewTextColorGreen: CGFloat = 1
        var previewTextColorBlue: CGFloat = 1
        var previewTextOpacity: CGFloat = 1
        /// Second line's digit size in a two-line stack, under
        /// emphasize-first (otherwise line 2 follows the number size).
        var previewSecondLineFontSize: CGFloat = 8
        /// Unit ink (sRGB + opacity), separate from the digit ink above:
        /// the unit letters in a two-line stack and the whole unit line in
        /// single-unit mode. Defaults match the digit ink (white, opaque).
        var previewUnitTextColorRed: CGFloat = 1
        var previewUnitTextColorGreen: CGFloat = 1
        var previewUnitTextColorBlue: CGFloat = 1
        var previewUnitTextOpacity: CGFloat = 1
        /// Opacity of the tag fill/stroke itself (back copy included).
        var previewTagOpacity: CGFloat = 1
        /// Horizontal alignment of every tag text line (value, unit, both
        /// values in a two-line stack); centre = shipped look.
        var previewTextAlignment: DealTagTextAlignment = .centre
        /// Contour/level stroke width (pt).
        var previewContourWidth: CGFloat = 0.8
        /// Flip-calendar look: each digit on its own dark card cell with a
        /// mid seam, drawn in a bold monospaced face (preview trial).
        var previewFlipCards = false
        /// Tag layout for the flip trial (upright = shipped price tag).
        var previewFlipLayout: DealTagLayout = .upright
        /// Motif layout only: render the values as plain beside-quota text
        /// (10pt light monospaced digits at the reading rows' centres,
        /// short unit caps below in tag green) instead of flip columns.
        var previewMotifPlainValues = false
        /// Motif plain values with 2+ segments: stack the values in rows
        /// centred on the beside readings (`midY ± dualLineOffset`), each
        /// row `digits + unit letter` inline at the digit font (unit ink =
        /// the first-letter ink), instead of side-by-side columns with
        /// units below. One segment keeps the column layout. The shipped
        /// two-value look sets this on.
        var previewMotifStackedRows = false
        /// Motif plain values only: expand each unit letter to its short
        /// word (`d` → `DAY`, `h` → `HR`, `m` → `MIN`, `s` → `SEC`) when
        /// splitting columns. Idempotent for already-expanded units, so
        /// the preview's Short form (pre-expanded) is unaffected. The
        /// shipped look sets this on.
        var previewMotifShortUnits = false
        /// Motif plain values only: draw a colon between the value
        /// columns, with this much space on each side of it (pt).
        var previewMotifColon = false
        var previewMotifColonGap: CGFloat = 2
        /// Motif layout only: horizontal gap between the tag motif and the
        /// values beside it (pt). Default is the former hardcoded 3pt.
        var previewMotifGap: CGFloat = 3
        /// Motif layout only: size of the motif tag (pt).
        var previewMotifWidth: CGFloat = 11
        var previewMotifHeight: CGFloat = 16
        /// Motif layout only: extra rotation (degrees, screen-clockwise
        /// positive like the back-tag fan) applied to the whole motif —
        /// both tags and any printed label turn together about the
        /// punched-hole pivot; the beside values stay put.
        var previewMotifOverallRotation: CGFloat = 0
        /// Motif plain values only: unit-cap ink (sRGB) and weight. Opacity
        /// reuses `previewUnitTextOpacity`. Defaults reproduce the shipped
        /// trial look (tag green, thin).
        var previewMotifUnitColorRed: CGFloat = 24 / 255
        var previewMotifUnitColorGreen: CGFloat = 113 / 255
        var previewMotifUnitColorBlue: CGFloat = 45 / 255
        var previewMotifUnitWeight: MotifUnitWeight = .thin
        /// Motif plain values only: ink for the unit's first letter only
        /// (sRGB + its own opacity), so the `h` of `hr` can take a
        /// stronger/different colour than the remaining letters, which
        /// reuse `previewUnitTextOpacity`. Defaults to the unit green
        /// above at full opacity.
        var previewMotifUnitFirstLetterColorRed: CGFloat = 24 / 255
        var previewMotifUnitFirstLetterColorGreen: CGFloat = 113 / 255
        var previewMotifUnitFirstLetterColorBlue: CGFloat = 45 / 255
        var previewMotifUnitFirstLetterOpacity: CGFloat = 1
        /// Motif layout only: text printed vertically on the motif tag
        /// (e.g. `FREE`, `50%`); empty draws nothing. Size is honoured
        /// regardless of tag width (centred, no side padding); drawing
        /// shrinks it only to fit the tag body's length.
        var previewMotifTagText = ""
        var previewMotifTagTextSize: CGFloat = 6
        /// Extra tracking between printed tag-text letters (pt; negative
        /// pulls the letters closer together).
        var previewMotifTagTextKern: CGFloat = 0
        /// Ink for the printed tag text (sRGB; alpha reuses
        /// `previewTextOpacity`). Defaults to white, the former
        /// borrowed text colour.
        var previewMotifTagTextColorRed: CGFloat = 1
        var previewMotifTagTextColorGreen: CGFloat = 1
        var previewMotifTagTextColorBlue: CGFloat = 1
        /// Motif plain values only: digit size/weight for the value row
        /// when `previewMatchReadingRows` is off. On, the digits match
        /// the beside quota readings exactly (font, ink, kern) instead.
        var previewMotifDigitSize: CGFloat = 10
        var previewMotifDigitWeight: MotifUnitWeight = .light
        /// Gap between side-by-side flip values (pt).
        var previewFlipSegmentGap: CGFloat = 5
        /// Gap between a flip column's digit cards and its unit label (pt).
        var previewFlipUnitGap: CGFloat = 1.2
        /// Height cap for a sideways (apex left/right) tag (pt): shorter
        /// than the row so the back copy, fanned at the full
        /// `backTagAngleDegrees` (~12°) about the hole, has headroom to
        /// peek out instead of throwing the far end outside the row.
        var previewSidewaysTagMaxHeight: CGFloat = 14
        /// Vertical shift of the whole tag within the row (pt, + = up on
        /// screen); text stays put, so this also moves the tag around its
        /// text. Sideways and upright tags (motif included).
        var previewTagVerticalOffset: CGFloat = 0
        /// Vertical shift of the tag's text within the tag (pt, + = up),
        /// on top of the match-rows / extra-text-raise placement.
        var previewTextVerticalOffset: CGFloat = 0
        /// Horizontal shift of the tag's content within the tag (pt,
        /// + = right) for the flip layouts (sideways usable span, upright
        /// and motif columns).
        var previewContentHorizontalOffset: CGFloat = 0
        /// Pad each value's number to two digits (`4d` → `04d`).
        var previewPadZeros = false
        /// Ink for the added leading zero only (sRGB + opacity), so the
        /// placeholder zero can grey out instead of taking the digit ink.
        var previewZeroTextColorRed: CGFloat = 154 / 255
        var previewZeroTextColorGreen: CGFloat = 163 / 255
        var previewZeroTextColorBlue: CGFloat = 181 / 255
        var previewZeroTextOpacity: CGFloat = 0.35
        /// Flipper card box fill (picked colour at its own opacity); the
        /// mid seam line takes this same colour. Default is the original
        /// near-black 92% card.
        var previewFlipperBoxColorRed: CGFloat = 0.07
        var previewFlipperBoxColorGreen: CGFloat = 0.07
        var previewFlipperBoxColorBlue: CGFloat = 0.08
        var previewFlipperBoxOpacity: CGFloat = 0.92
        /// Middle opacity of each flipper box's transparency gradient,
        /// as a fraction of the box opacity (1 = full box opacity at the
        /// card middle, fading to transparent toward the edges).
        var previewFlipperGradientStrength: CGFloat = 1
        /// Invert the box gradient: picked middle opacity at the centre
        /// rising to full box opacity toward the edges instead of fading
        /// out. The digit glyphs take the same vertical profile.
        var previewFlipperGradientFlipped = false
        /// How far the box gradient spreads from the card middle toward
        /// the edges, as a fraction of the card height (0.5 = reaches the
        /// edges at full softness, smaller = a tighter band at the seam).
        var previewFlipperGradientSpread: CGFloat = 0.5
        var sidePadding: CGFloat = 0
        var minWidth: CGFloat = 14
        var lift: CGFloat = 0.5
        var apexDegrees: CGFloat = 115
        var fontSize: CGFloat = 10
        /// Upward offset of the countdown text from its canonical centred
        /// beside position (`midY`, or `midY ± dualLineOffset` for two lines);
        /// 0 keeps it exactly where ordinary beside text sits vertically.
        var extraTextRaise: CGFloat = 0
        var holeScale: CGFloat = 0.8
        /// Distance from the row bottom to the tag's bottom edge (0 = flush).
        var bottomInset: CGFloat = 1.2
        /// Rotation of the tag copy behind the main tag, about the punched
        /// hole. Negative is anticlockwise on screen, fanning the copy out
        /// on the right like a stacked pair of price tags; 0 hides the fan.
        var backTagAngleDegrees: CGFloat = -12
        /// Shade of the back tag as a fraction blended toward black
        /// (0 = same green as the main tag, 1 = black).
        var backTagShade: CGFloat = 0.45
        /// Rounding for every tag corner: bottom corners and the apex take
        /// this as a true radius; the obtuse shoulders take it as a tangent
        /// length so they read as round as the bottom. 0 = square/pointed.
        var cornerRadius: CGFloat = 3
        /// Preview experiments: paint mode below (solid = shipped look).
        var renderMode: DealTagRenderMode = .solid
        /// Level-mode fill fraction remaining (1 = full, 0 = drained); the
        /// preview slider simulates elapsed time (no deal start in catalog).
        var levelFraction: CGFloat = 1
        /// Contour-mode text colour: true = tag colour, false = white.
        var contourTextUsesTagColor: Bool = false
        /// Main tag colour (sRGB components); the back copy shades from this.
        /// Shipped look (`default`) uses bright deal green (`#2db84e`).
        var tagColorRed: CGFloat = 24 / 255
        var tagColorGreen: CGFloat = 113 / 255
        var tagColorBlue: CGFloat = 45 / 255

        /// Shipped look, sourced from `Metrics` so preview defaults can't drift.
        /// The vertical tag ships as the motif look (2026-12-12): a small
        /// tilted `FREE` tag beside plain values — two stacked rows with
        /// single-letter units (`08 D` over `13 H`) in the two-value
        /// presentation, one column with a short-unit word below in the
        /// one-value presentation — baked from the motif preview's
        /// tuned settings.
        static var `default`: DealTagGeometry {
            let m = Metrics()
            let ink = m.dealVerticalTagInk.usingColorSpace(.sRGB) ?? m.dealVerticalTagInk
            var result = DealTagGeometry(
                sidePadding: m.dealVerticalTagSidePadding,
                minWidth: m.dealVerticalTagMinWidth,
                lift: m.dealVerticalTagLift,
                apexDegrees: m.dealVerticalTagApexDegrees,
                fontSize: m.dealTagFont.pointSize,
                extraTextRaise: -1.5,
                holeScale: m.dealVerticalTagHoleScale,
                bottomInset: m.dealVerticalTagBottomInset,
                backTagAngleDegrees: m.dealVerticalTagBackAngleDegrees,
                backTagShade: m.dealVerticalTagBackShade,
                cornerRadius: m.dealVerticalTagCornerRadius,
                renderMode: .solid,
                levelFraction: 1,
                contourTextUsesTagColor: false,
                tagColorRed: ink.redComponent,
                tagColorGreen: ink.greenComponent,
                tagColorBlue: ink.blueComponent
            )
            // Motif look (baked from the motif preview's pasted settings).
            result.previewFlipLayout = .motifLeft
            result.previewMotifPlainValues = true
            result.previewMotifStackedRows = true
            result.previewMotifShortUnits = true
            result.previewMatchReadingRows = false
            result.previewMotifDigitSize = 10
            result.previewMotifDigitWeight = .light
            result.previewValueExtraKern = -0.75
            result.previewPadZeros = true
            result.previewZeroTextColorRed = 1
            result.previewZeroTextColorGreen = 1
            result.previewZeroTextColorBlue = 1
            result.previewZeroTextOpacity = 0.498
            result.previewMotifColon = false
            result.previewMotifColonGap = 0
            result.previewFlipSegmentGap = 0
            result.previewUnitFontSize = 8
            result.previewMotifUnitWeight = .light
            result.previewMotifUnitColorRed = 45 / 255
            result.previewMotifUnitColorGreen = 184 / 255
            result.previewMotifUnitColorBlue = 78 / 255
            result.previewMotifUnitFirstLetterColorRed = 45 / 255
            result.previewMotifUnitFirstLetterColorGreen = 184 / 255
            result.previewMotifUnitFirstLetterColorBlue = 78 / 255
            result.previewMotifUnitFirstLetterOpacity = 1
            result.previewUnitExtraKern = -0.5
            result.previewUnitTextOpacity = 0.5
            result.previewFlipUnitGap = 0
            result.previewMotifGap = 0
            result.previewMotifWidth = 9
            result.previewMotifHeight = 22
            result.previewMotifOverallRotation = 12.2
            result.previewMotifTagText = "FREE"
            result.previewMotifTagTextSize = 8
            result.previewMotifTagTextKern = -1
            result.previewMotifTagTextColorRed = 12 / 255
            result.previewMotifTagTextColorGreen = 57 / 255
            result.previewMotifTagTextColorBlue = 23 / 255
            result.previewTextVerticalOffset = -0.2
            // Flipped image coordinates: −0.5 lifts the tag visually so the
            // pair (rotated about its hole, back copy peeking low) sits
            // optically centred on the row its values anchor to.
            result.previewTagVerticalOffset = -0.5
            result.previewContentHorizontalOffset = 1.5
            return result
        }

        /// Copy retuned for a menu-bar beside-text size: digit and tag
        /// fonts track the size; unit caps keep the shipped 0.8 ratio,
        /// rounded (10pt beside → 8pt units, 12pt → 10pt). The motif
        /// sticker itself (box, FREE lettering) is unchanged. Identity
        /// at the canonical 10pt, so callers can apply it unconditionally.
        func scaled(besideTextSize: CGFloat) -> DealTagGeometry {
            guard besideTextSize != 10 else { return self }
            var copy = self
            copy.fontSize = besideTextSize
            copy.previewMotifDigitSize = besideTextSize
            let unitSize = (besideTextSize * 0.8).rounded()
            copy.previewUnitFontSize = unitSize
            copy.previewUnitFirstFontSize = unitSize
            return copy
        }
    }

    struct SplitPeriod {
        var usedPct: Double?
        var elapsedPct: Double?
        var remaining: String?
        var quotaColor: NSColor?
        var blinkOff: Bool
        /// When set, overrides `Reading.quotaRemaining` for this lobe only (lockout recover paint).
        var quotaShowsRemaining: Bool? = nil
    }

    struct CodexSplit {
        var short: SplitPeriod?
        var weekly: SplitPeriod
    }

    struct Dial {
        var avatar: BarIcon.Avatar
        /// Beside the ring when Show icons is on, and inside when Center is Icon.
        var showAvatar: Bool
        /// One fill, or Models + Other concentric (outer → inner).
        var usedPcts: [Double?]
        /// Pace colors parallel to `usedPcts`; ignored in monochrome.
        var brandColors: [NSColor?]
        /// Center / beside avatar tint; nil → first fill color, else ink.
        var avatarColor: NSColor? = nil
        /// 0–100 period elapsed; nil → no timeline (and no beside elapsed %).
        var elapsedPct: Double?
        /// Nil keeps the elapsed ring continuous.
        var segmentCount: Int? = nil
        var remaining: String?
        /// Stacked lockout countdown beside the dial, deal-tag print (`<days>D`/`<hours>H`, `<hours>H`/`<minutes>M`, or `<minutes>M`/`<seconds>S`; zero-padded unless both values are single-digit).
        /// When set, replaces ordinary beside readings for this dial; never drawn in the dial center.
        var lockoutBesideStack: [String]? = nil
        /// Deal timeout stack (`<days>d`/`<hours>h` ≥ 24h, `<hours>h`/`<minutes>m` below)
        /// appended as its own column after this dial's ordinary beside readings.
        /// Ignored while `lockoutBesideStack` is set; drawn regardless of beside toggles.
        var dealBesideStack: [String]? = nil
        /// Rendering of `dealBesideStack`: green text or vertical price tag.
        var dealBesideStyle: DealBesideStyle = .text
        /// Vertical-tag geometry overrides (preview tweaking; default = shipped look).
        var dealTagGeometry: DealTagGeometry = .default
        /// Which `usedPcts` index drives the beside used % (Models ↔ Other blink).
        var displayedUsedIndex: Int
        /// Parallel to `usedPcts`. Off beat of the bar-style significant-pace blink.
        var blinkOff: [Bool] = []
        var codexSplit: CodexSplit? = nil
        /// When set (0…1), draw exhausted lockout recovery: dim dial under a clockwise pie reveal.
        /// Nil keeps ordinary quota fill.
        var lockoutRevealPct: Double? = nil
        /// Bright layer under the pie clip. Dim base always uses this dial’s body (exhausted combo).
        /// Nil → reuse the same body (legacy same-dial reveal). `.waitMotif` replaces the body with the
        /// tall glass-mug glyph + sinking coffee level (no weekly used payload).
        var lockoutRevealBright: LockoutRevealBright? = nil
        /// Static pale last-read paint (same alphas as lockout dim). Used for Blocked preview.
        var paleReading: Bool = false
        /// Auth-error greying (menu bar): this dial renders grey/dim while
        /// the shared Cursor credentials are rejected. Set only on the
        /// auth-bound dials (Cursor, Grok); Codex keeps its colour.
        var authGreyed: Bool = false
        /// Travelling-segment phase (animation tick) for the time ring:
        /// a single segment orbits the timeline ring while auth-greyed;
        /// nil draws the static elapsed highlight instead.
        var authTravelPhase: Int? = nil
    }

    /// What the lockout pie reveals as it grows.
    enum LockoutRevealBright {
        /// Full weekly ring only (no 5h top segment). Earlier preview experiment.
        case fullWeekly(SplitPeriod)
        /// Combo split with recovered 5h (green + full) and the current weekly lobe.
        case recoveredCombo(short: SplitPeriod, weekly: SplitPeriod)
        /// Tall glass mug glyph in dial-critical red (grey in monochrome); coffee
        /// level and steam waves fall (full → empty, 5 → 0) as the reveal fraction
        /// grows. No disk, crown, or pie.
        case waitMotif
    }

    /// Wait-motif inks (absolute menu-bar colors, ignoring window appearance).
    /// Color: dial-critical red (`#fc8780`) cup, coffee and timeout unit
    /// letter. Monochrome: `#9e9e9e` glass with white coffee; unit letters
    /// print as white@0.62 (≈ `#9e9e9e` on a dark bar — alpha is what
    /// survives `.template` rendering, see `monochromeUnitInk`).
    /// Leading zeros print `#9e9e9e` in Color, white@0.62 in Monochrome —
    /// the same lighter grey as the Monochrome unit letters, and the
    /// same zero shade as the deal indicator in both modes.
    private struct WaitMotifPalette {
        var cup: NSColor
        /// Coffee fill: same red as the glass by pace; white in Monochrome
        /// so the sinking level reads against the grey outline.
        var coffee: NSColor
        var timeoutUnit: NSColor
        var timeoutZero: NSColor

        static func resolve(colorMode: IconColorMode) -> WaitMotifPalette {
            let zeroGrey = NSColor(srgbRed: 0x9e / 255, green: 0x9e / 255, blue: 0x9e / 255, alpha: 1)
            switch colorMode {
            case .byLevel:
                let red = NSColor(srgbRed: 0xfc / 255, green: 0x87 / 255, blue: 0x80 / 255, alpha: 1)
                return WaitMotifPalette(cup: red, coffee: red, timeoutUnit: red, timeoutZero: zeroGrey)
            case .monochrome:
                let grey = NSColor(srgbRed: 0x9e / 255, green: 0x9e / 255, blue: 0x9e / 255, alpha: 1)
                return WaitMotifPalette(
                    cup: grey, coffee: .white,
                    timeoutUnit: .white.withAlphaComponent(0.62),
                    timeoutZero: .white.withAlphaComponent(0.62)
                )
            }
        }
    }

    private struct Metrics {
        /// Beside-text size (pt): 10 = canonical Small, 12 = Large
        /// (Settings → Display → Menu bar text size). Drives every
        /// beside-ring font below; dials and in-ring centres keep theirs.
        var besideTextSize: CGFloat = 10
        let height: CGFloat = 22
        let midY: CGFloat = 11
        let avatar: CGFloat = 10
        let ringD: CGFloat = 21
        var ringR: CGFloat { ringD / 2 }
        let gap: CGFloat = 3
        let ringGap: CGFloat = RingIcon.dialSpacing
        let avatarGap: CGFloat = 2
        let metricGap: CGFloat = 2
        /// Beside gap after the wait-motif dial slot (lockout column only).
        /// The mug's handle ink ends ~4.4pt inside the slot edge, so this pulls
        /// the timeout print to the deal look's ~2pt ink-to-text gap.
        let lockoutMetricGap: CGFloat = -2.4
        let outerR: CGFloat = 9.8
        let timelineStroke: CGFloat = 1.6
        let quotaStroke: CGFloat = 1.6
        let ringGapStroke: CGFloat = 0.8
        var singleStroke: CGFloat { quotaStroke * 2 }
        /// Changes the glyph size in a dual-value stack beside the ring.
        var dualFontSize: CGFloat { besideTextSize }
        /// Distance from the row midpoint to each dual-stack baseline; lower values close the line gap.
        /// Scales with the beside size (4.5pt at 10pt, 5.4pt at 12pt) so
        /// stacked lines keep the shipped proportional gap.
        var dualLineOffset: CGFloat { besideTextSize * 0.45 }
        /// All beside-ring text renders in the true monospaced light font
        /// (`.AppleSystemUIFontMonospaced-Light`), the same family as the
        /// lockout stack and deal values, so digits and unit letters share
        /// one advance everywhere beside the dials (the deal tag's `FREE`
        /// sticker lettering is the only exception). Centre-locked text
        /// keeps its own weights.
        var dualFont: NSFont { .monospacedSystemFont(ofSize: dualFontSize, weight: .light) }
        /// Single percent beside the ring (used or elapsed only). Converged to the
        /// canonical 10pt light beside size (2026-12-11) — every beside-ring text shares it.
        var singleFont: NSFont { .monospacedSystemFont(ofSize: dualFontSize, weight: .light) }
        /// Remaining-time beside column (third reading / lone secondary). Also 10pt light.
        var besideRemainingFont: NSFont { .monospacedSystemFont(ofSize: dualFontSize, weight: .light) }
        let centerFont: NSFont = .systemFont(ofSize: 8.5, weight: .regular)
        /// Legacy lockout center countdown (non–wait-motif paths).
        let lockoutCenterFont: NSFont = .systemFont(ofSize: 9.4, weight: .medium)
        /// Stacked wait-motif beside countdown, deal-tag print (`02D` / `03H`, `01H` / `49M`, or `42M` / `10S`).
        /// Canonical beside-ring size and ±`dualLineOffset` centres, in a true
        /// monospaced font so digits and unit letters share one advance.
        var lockoutBesideFont: NSFont { .monospacedSystemFont(ofSize: besideTextSize, weight: .light) }
        /// Deal timeout text (`.text` style): the same true monospaced font
        /// as the lockout stack, so the two timeout prints match.
        var dealBesideFont: NSFont { .monospacedSystemFont(ofSize: besideTextSize, weight: .light) }
        /// Deal-green tint for the deal timeout column beside the Cursor dials
        /// (matches the panel deal pill, `CursorBenchDealsReferenceRow.dealGreen`).
        let dealBesideInk = NSColor(srgbRed: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255, alpha: 1)
        /// Vertical-tag fill only: bright deal green (2026-12-12, the
        /// motif look). Green-text style keeps `dealBesideInk` (same green).
        let dealVerticalTagInk = NSColor(srgbRed: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255, alpha: 1)
        /// Grey for auth-greyed dials (matches QuotAIApp's unavailable quota grey).
        let authGreyInk = NSColor(srgbRed: 0x9c / 255, green: 0x9c / 255, blue: 0xa3 / 255, alpha: 1)
        /// Vertical price tag (`.verticalTag`): tag sized tight to its longest
        /// line (no side padding, 14pt minimum), with a darker copy behind it
        /// rotated `dealVerticalTagBackAngleDegrees` about the punched hole so
        /// it peeks out on the right like a stacked pair of price tags (a
        /// small angle such as 1.6° peeks under a point — invisible at this
        /// size; its rightward overhang is reserved in the column width).
        /// Text sits at the canonical beside centres (`midY ± dualLineOffset`,
        /// or `midY` for one line) in 10pt light white, unit letters in the
        /// same light monospaced font (`drawText` default). Every corner is rounded
        /// (`dealVerticalTagCornerRadius`): shoulders by tangent length to
        /// match the bottom corners visually, apex blunt-rounded.
        /// Apex lifted `dealVerticalTagLift` (just crops at the image top); the
        /// bottom stops `dealVerticalTagBottomInset` short of the row bottom. The
        /// shoulder drop scales with tag width to hold the apex angle at
        /// `dealVerticalTagApexDegrees` (109.5°, never the sharp ~81° a fixed drop
        /// gives a narrow tag).
        let dealVerticalTagSidePadding: CGFloat = 0
        let dealVerticalTagMinWidth: CGFloat = 13
        let dealVerticalTagLift: CGFloat = 0.5
        let dealVerticalTagBottomInset: CGFloat = 1.2
        let dealVerticalTagBackAngleDegrees: CGFloat = -8
        let dealVerticalTagBackShade: CGFloat = 0.45
        let dealVerticalTagApexDegrees: CGFloat = 109.5
        let dealVerticalTagCornerRadius: CGFloat = 2
        let dealVerticalTagHoleScale: CGFloat = 0.8
        var dealTagFont: NSFont { .monospacedSystemFont(ofSize: besideTextSize, weight: .light) }
        /// Tighten remaining-time glyphs inside the ring.
        let centerKern: CGFloat = -0.9
        /// Beside text at 8pt. Scaled with font size in `tracking(for:font:)`.
        let besideKern: CGFloat = -0.8
    }

    static func image(
        dials: [Dial],
        showAvatarsBeside: Bool,
        showUsedPercent: Bool,
        showElapsedPercent: Bool,
        showRemainingBeside: Bool,
        /// Non-nil → one beside slot blinks elapsed % ↔ time to reset (phase = show remaining).
        alternateShowsRemaining: Bool? = nil,
        ringCenter: RingCenterContent,
        colorMode: IconColorMode,
        reading: Reading = Reading(),
        foreground ink: NSColor,
        /// Beside-text size in points (10 Small / 12 Large, Settings →
        /// Display → Menu bar text size). Deal geometry is scaled
        /// separately by the caller (`DealTagGeometry.scaled(besideTextSize:)`).
        besideTextSize: CGFloat = 10
    ) -> NSImage {
        let m = Metrics(besideTextSize: besideTextSize)
        typealias BesideColumn = (lines: [(text: String, faded: Bool)], alternatives: [String])

        func besideReadings(used: Double?, elapsed: Double?, remaining: String?, window: String? = nil) -> [BesideColumn] {
            var lines: [(text: String, faded: Bool)] = []
            var widthExtras: [String] = []
            func percent(_ value: Double?, remaining: Bool) -> String {
                RingDialSegments.readout(value, showsRemaining: remaining).map(QuotaPercent.format) ?? "—"
            }
            if showUsedPercent {
                lines.append((percent(used, remaining: reading.quotaRemaining), false))
            }
            if let showRem = alternateShowsRemaining {
                let elapsedText = percent(elapsed, remaining: reading.timeRemaining)
                let remText = remaining.flatMap { $0.isEmpty ? nil : RemainingTime.menuBarLabel($0) } ?? "—"
                lines.append((showRem ? remText : elapsedText, showRem))
                widthExtras = [elapsedText, remText]
            } else {
                if showElapsedPercent {
                    lines.append((percent(elapsed, remaining: reading.timeRemaining), true))
                }
                if showRemainingBeside {
                    lines.append((remaining.flatMap { $0.isEmpty ? nil : RemainingTime.menuBarLabel($0) } ?? "—", true))
                }
            }
            if let window, !lines.isEmpty {
                // Codex window prefix prints like the deal units (`5H 38%`).
                let windowLabel = RemainingTime.menuBarLabel(window)
                lines[0].text = "\(windowLabel) \(lines[0].text)"
                if lines.count == 1 { widthExtras = widthExtras.map { "\(windowLabel) \($0)" } }
            }
            switch lines.count {
            case 0: return []
            case 1, 2: return [(lines, widthExtras)]
            default: return [(Array(lines.prefix(2)), []), (Array(lines.suffix(1)), [])]
            }
        }

        /// The deal timeout is appended as its dial's last column (never on a lockout dial).
        func isDealColumn(_ dial: Dial, columns: [BesideColumn], col: Int) -> Bool {
            dial.lockoutBesideStack == nil
                && !(dial.dealBesideStack?.isEmpty ?? true)
                && col == columns.count - 1
        }

        let besideColumns = dials.map { dial -> [BesideColumn] in
            if let stack = dial.lockoutBesideStack, !stack.isEmpty {
                return [(stack.map { (text: $0, faded: false) }, [])]
            }
            var columns: [BesideColumn]
            if let split = dial.codexSplit {
                let shortColumns = split.short.map {
                    besideReadings(used: $0.usedPct, elapsed: $0.elapsedPct, remaining: $0.remaining, window: "5h")
                } ?? []
                let weekly = split.weekly
                columns = shortColumns + besideReadings(used: weekly.usedPct, elapsed: weekly.elapsedPct,
                                                      remaining: weekly.remaining, window: "7d")
            } else {
                let usedIdx = min(max(dial.displayedUsedIndex, 0), max(dial.usedPcts.count - 1, 0))
                let used = dial.usedPcts.indices.contains(usedIdx) ? dial.usedPcts[usedIdx] : nil
                columns = besideReadings(used: used, elapsed: dial.elapsedPct, remaining: dial.remaining)
            }
            // Deal timeout rides after the ordinary readings as its own column,
            // even when every beside toggle is off (columns is then empty).
            if let deal = dial.dealBesideStack, !deal.isEmpty {
                // Capital units in every style (`8d` → `8D`, lone `d` → `D`).
                let lines = deal.enumerated().map {
                    (text: RemainingTime.menuBarLabel($0.element), faded: $0.offset > 0)
                }
                columns.append((lines, []))
            }
            return columns
        }
        let columnCount = besideColumns.map(\.count).max() ?? 0
        let columnWidths = (0..<columnCount).map { col in
            besideColumns.enumerated().compactMap { dialIdx, columns -> CGFloat? in
                guard columns.indices.contains(col) else { return nil }
                let column = columns[col]
                if isDealColumn(dials[dialIdx], columns: columns, col: col) {
                    switch dials[dialIdx].dealBesideStyle {
                    case .verticalTag, .tagOneValue:
                        return dealVerticalTagWidth(lines: column.lines.map(\.text), geometry: dials[dialIdx].dealTagGeometry, metrics: m)
                    case .tagOnly:
                        // Tag alone: reserve only the fanned motif pair.
                        return flipMotifReservedWidth(geometry: dials[dialIdx].dealTagGeometry)
                    case .text: break
                    }
                }
                let font: NSFont = {
                    if dials[dialIdx].lockoutBesideStack != nil { return m.lockoutBesideFont }
                    if isDealColumn(dials[dialIdx], columns: columns, col: col) { return m.dealBesideFont }
                    if column.lines.count > 1 { return m.dualFont }
                    return columns.count == 1 ? m.singleFont : m.besideRemainingFont
                }()
                // Every beside print carries the deal-style digit–unit gap
                // (`01D`, `5D`, `5H 38%`, `38 %`): `%` is a unit boundary too.
                return textWidth(column.lines.map(\.text) + column.alternatives, font: font, besideKern: m.besideKern,
                                 unitGap: digitUnitGap)
            }.max() ?? 0
        }

        var width: CGFloat = imageEdgePadding
        for (i, dial) in dials.enumerated() {
            if i > 0 { width += m.ringGap }
            if showAvatarsBeside, dial.showAvatar { width += m.avatar + m.avatarGap }
            width += m.ringD
            for (col, colWidth) in columnWidths.prefix(besideColumns[i].count).enumerated() {
                let gap = (col == 0 && dials[i].lockoutBesideStack != nil) ? m.lockoutMetricGap : m.metricGap
                width += gap + colWidth
            }
        }
        width += imageEdgePadding

        let image = NSImage(size: NSSize(width: width, height: m.height), flipped: true) { _ in
            var x: CGFloat = imageEdgePadding
            for (i, dial) in dials.enumerated() {
                if i > 0 { x += m.ringGap }
                let avatarColor: NSColor = {
                    if dial.authGreyed { return m.authGreyInk }
                    if let custom = dial.avatarColor { return custom }
                    if colorMode == .byLevel, let brand = dial.brandColors.first ?? nil {
                        return brand
                    }
                    return ink
                }()
                if showAvatarsBeside, dial.showAvatar {
                    BarIcon.drawAvatar(
                        dial.avatar,
                        in: NSRect(x: x, y: m.midY - m.avatar / 2, width: m.avatar, height: m.avatar),
                        ink: avatarColor
                    )
                    x += m.avatar + m.avatarGap
                }
                let cx = x + m.ringR
                drawDial(
                    dial,
                    at: CGPoint(x: cx, y: m.midY),
                    colorMode: colorMode,
                    ringCenter: ringCenter,
                    avatarColor: avatarColor,
                    reading: reading,
                    ink: ink,
                    metrics: m
                )
                x += m.ringD
                let columns = besideColumns[i]
                let lockoutStack = dial.lockoutBesideStack != nil
                // Lockout timeout print, deal-tag style: white digits, faded leading zeros, mode unit ink.
                let lockoutPalette = WaitMotifPalette.resolve(colorMode: colorMode)
                let lockoutUnitInk = lockoutPalette.timeoutUnit
                let lockoutZeroInk = lockoutPalette.timeoutZero
                // Deal column ink: deal green by pace, plain dial ink in Monochrome.
                let dealInk = colorMode == .monochrome ? ink : m.dealBesideInk
                // Ordinary unit ink follows the same rule as the deal/wait
                // prints: the associated thing's colour, dimmed. The
                // ordinary thing prints white, so every unit (`D`/`H`/`%`/…)
                // is white@0.62 in both modes (deal/lockout units instead
                // take their thing's green/red in Color, white@0.62 in
                // Monochrome, via `dealUnitInk`/`lockoutUnitInk`).
                let ordinaryUnitInk: NSColor? = monochromeUnitInk
                for (col, column) in columns.enumerated() {
                    let lines = column.lines
                    let gap = (col == 0 && lockoutStack) ? m.lockoutMetricGap : m.metricGap
                    let labelX = x + gap
                    let colWidth = columnWidths[col]
                    let isDealColumn = isDealColumn(dial, columns: columns, col: col)
                    // Auth-greyed dials dim their ordinary beside readings too
                    // (deal-column ink and the lockout stack keep their own).
                    let dialInk = dial.authGreyed ? ink.withAlphaComponent(0.45) : ink
                    if isDealColumn, dial.dealBesideStyle != .text {
                        drawDealTag(lines: lines, style: dial.dealBesideStyle,
                                    geometry: dial.dealTagGeometry,
                                    x: labelX, midY: m.midY, colorMode: colorMode, metrics: m)
                    } else if lockoutStack, lines.count >= 2 {
                        let n = lines.count
                        let step = m.dualLineOffset * 2
                        let origin = m.midY - step * CGFloat(n - 1) / 2
                        for (idx, line) in lines.enumerated() {
                            let lineW = textWidth(
                                [line.text],
                                font: m.lockoutBesideFont,
                                besideKern: m.besideKern,
                                unitGap: digitUnitGap
                            )
                            drawText(
                                line.text,
                                x: labelX + colWidth - lineW,
                                midY: origin + step * CGFloat(idx),
                                font: m.lockoutBesideFont,
                                ink: ink,
                                unitInk: lockoutUnitInk,
                                leadingZeroInk: lockoutZeroInk,
                                besideKern: m.besideKern,
                                unitGap: digitUnitGap
                            )
                        }
                    } else if lines.count == 2 {
                        let topInk = isDealColumn ? dealInk : dialInk
                        let bottomInk = isDealColumn
                            ? dealUnitInk(colorMode: colorMode)
                            : (lines[1].faded ? dialInk.withAlphaComponent(0.72) : dialInk)
                        let stackFont = isDealColumn ? m.dealBesideFont : m.dualFont
                        let unitInk = isDealColumn ? nil : ordinaryUnitInk
                        drawText(lines[0].text, x: labelX, midY: m.midY - m.dualLineOffset, font: stackFont, ink: topInk, unitInk: unitInk, besideKern: m.besideKern, unitGap: digitUnitGap)
                        drawText(
                            lines[1].text,
                            x: labelX,
                            midY: m.midY + m.dualLineOffset,
                            font: stackFont,
                            ink: bottomInk,
                            unitInk: unitInk,
                            besideKern: m.besideKern,
                            unitGap: digitUnitGap
                        )
                    } else if let only = lines.first {
                        let loneColumn = columns.count == 1
                        let font = lockoutStack
                            ? m.lockoutBesideFont
                            : (isDealColumn ? m.dealBesideFont
                                : (loneColumn ? m.singleFont : m.besideRemainingFont))
                        let lineInk = lockoutStack
                            ? ink
                            : (isDealColumn
                                ? dealInk
                                : (only.faded ? dialInk.withAlphaComponent(0.85) : dialInk))
                        let drawX: CGFloat = {
                            guard lockoutStack else { return labelX }
                            let lineW = textWidth([only.text], font: font, besideKern: m.besideKern,
                                                  unitGap: digitUnitGap)
                            return labelX + colWidth - lineW
                        }()
                        drawText(
                            only.text,
                            x: drawX,
                            midY: m.midY,
                            font: font,
                            ink: lineInk,
                            unitInk: lockoutStack ? lockoutUnitInk : (isDealColumn ? dealUnitInk(colorMode: colorMode) : ordinaryUnitInk),
                            leadingZeroInk: lockoutStack ? lockoutZeroInk : nil,
                            besideKern: m.besideKern,
                            unitGap: digitUnitGap
                        )
                    }
                    x += gap + colWidth
                }
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - Dial drawing

    private static func drawDial(
        _ dial: Dial,
        at center: CGPoint,
        colorMode: IconColorMode,
        ringCenter: RingCenterContent,
        avatarColor: NSColor,
        reading: Reading,
        ink: NSColor,
        metrics m: Metrics
    ) {
        let isWaitMotif: Bool = {
            if case .waitMotif = dial.lockoutRevealBright { return true }
            return false
        }()
        // Legacy lockout paths (fullWeekly / recoveredCombo) keep a red countdown on top.
        let lockoutTimeoutOnTop = dial.lockoutRevealPct != nil
            && !isWaitMotif
            && ringCenter == .remaining
            && !(dial.remaining?.isEmpty ?? true)
        let bodyCenter: RingCenterContent = lockoutTimeoutOnTop ? .none : ringCenter

        if let reveal = dial.lockoutRevealPct {
            let pct = min(max(reveal, 0), 1)
            if isWaitMotif {
                // Countdown lives in `lockoutBesideStack` beside the dial — never in the face.
                drawWaitMotifLockout(
                    at: center, fraction: pct,
                    colorMode: colorMode, metrics: m
                )
            } else {
                drawDialBody(dial, at: center, colorMode: colorMode, ringCenter: bodyCenter,
                             avatarColor: avatarColor, reading: reading, ink: ink, metrics: m, lockoutDim: true)
                if pct > 0.001 {
                    NSGraphicsContext.saveGraphicsState()
                    addPieRevealClip(at: center, fraction: pct, radius: m.outerR + m.timelineStroke)
                    drawLockoutRevealBright(
                        dial.lockoutRevealBright, fallback: dial, at: center, colorMode: colorMode,
                        ringCenter: bodyCenter, avatarColor: avatarColor, reading: reading, ink: ink, metrics: m
                    )
                    NSGraphicsContext.restoreGraphicsState()
                }
            }
            if lockoutTimeoutOnTop, let rem = dial.remaining {
                let countdownRed = NSColor(srgbRed: 0xfc / 255, green: 0x87 / 255, blue: 0x80 / 255, alpha: 1)
                drawCenterRemaining(rem, at: center, font: m.lockoutCenterFont, kern: m.centerKern,
                                    ink: countdownRed)
            }
        } else {
            drawDialBody(dial, at: center, colorMode: colorMode, ringCenter: ringCenter,
                         avatarColor: avatarColor, reading: reading, ink: ink, metrics: m,
                         lockoutDim: dial.paleReading)
        }
    }

    private static func drawCenterAvatar(
        _ avatar: BarIcon.Avatar,
        at center: CGPoint,
        avatarColor: NSColor,
        opacity: CGFloat,
        metrics m: Metrics
    ) {
        let stroke = m.singleStroke
        let innerR = usedRadiusTimeline(index: 0, stroke: stroke, metrics: m)
        let inset: CGFloat
        switch avatar {
        case .cursor, .grok: inset = 0.5
        case .codex: inset = 0.8
        }
        let s = max(0, (innerR - stroke / 2 - inset) * 2)
        BarIcon.drawAvatar(
            avatar,
            in: NSRect(x: center.x - s / 2, y: center.y - s / 2, width: s, height: s),
            ink: avatarColor,
            opacity: opacity
        )
    }

    private static func drawLockoutRevealBright(
        _ bright: LockoutRevealBright?,
        fallback dial: Dial,
        at center: CGPoint,
        colorMode: IconColorMode,
        ringCenter: RingCenterContent,
        avatarColor: NSColor,
        reading: Reading,
        ink: NSColor,
        metrics m: Metrics
    ) {
        switch bright {
        case .fullWeekly(let weekly):
            var body = dial
            body.codexSplit = nil
            body.usedPcts = [weekly.usedPct]
            body.brandColors = [weekly.quotaColor]
            body.avatarColor = .white
            body.elapsedPct = weekly.elapsedPct
            body.segmentCount = 7
            // Keep an explicit lockout timeout label when present.
            body.remaining = dial.remaining ?? weekly.remaining
            body.displayedUsedIndex = 0
            body.blinkOff = [weekly.blinkOff]
            drawDialBody(body, at: center, colorMode: colorMode, ringCenter: ringCenter,
                         avatarColor: .white, reading: reading, ink: ink, metrics: m, lockoutDim: false)
        case .recoveredCombo(let short, let weekly):
            drawCodexSplit(
                .init(short: short, weekly: weekly),
                at: center, reading: reading, colorMode: colorMode,
                ringCenter: ringCenter, centerRemaining: dial.remaining,
                ink: ink, metrics: m, lockoutDim: false
            )
        case .waitMotif:
            // Drawn in `drawDial` via `drawWaitMotifLockout`.
            break
        case nil:
            drawDialBody(dial, at: center, colorMode: colorMode, ringCenter: ringCenter,
                         avatarColor: avatarColor, reading: reading, ink: ink, metrics: m, lockoutDim: false)
        }
    }

    private static func drawDialBody(
        _ dial: Dial,
        at center: CGPoint,
        colorMode: IconColorMode,
        ringCenter: RingCenterContent,
        avatarColor: NSColor,
        reading: Reading,
        ink: NSColor,
        metrics m: Metrics,
        lockoutDim: Bool
    ) {
        if let split = dial.codexSplit {
            drawCodexSplit(split, at: center, reading: reading, colorMode: colorMode,
                           ringCenter: ringCenter, centerRemaining: dial.remaining,
                           ink: ink, metrics: m, lockoutDim: lockoutDim)
            return
        }
        let stroke = dial.usedPcts.count > 1 ? m.quotaStroke : m.singleStroke
        let hasTimeline = dial.elapsedPct != nil || (dial.authGreyed && dial.authTravelPhase != nil)
        let trackAlpha: CGFloat = lockoutDim ? 0.12 : 0.22
        let elapsedAlpha: CGFloat = lockoutDim ? 0.28 : 0.92
        let emptyAlpha: CGFloat = lockoutDim ? 0.10 : 0.18
        let fillAlpha: CGFloat = lockoutDim ? 0.32 : 1
        // Monochrome renders as a template mask, so grey shows as dimmed
        // alpha there; Color paints the grey ink itself instead.
        let greyDim: CGFloat = dial.authGreyed && colorMode == .monochrome ? 0.45 : 1
        let avatarOpacity: CGFloat = (lockoutDim ? 0.28 : 0.5) * greyDim

        if let elapsed = dial.elapsedPct {
            drawTimelineTrack(at: center, elapsedPct: elapsed, segmentCount: dial.segmentCount,
                              showsRemaining: reading.timeRemaining, ink: ink, metrics: m,
                              trackAlpha: trackAlpha, elapsedAlpha: elapsedAlpha,
                              travelPhase: dial.authGreyed ? dial.authTravelPhase : nil)
        } else if dial.authGreyed, let phase = dial.authTravelPhase {
            // No period yet (auth failed before the first successful fetch):
            // still draw the time ring so the travelling segment has
            // somewhere to travel.
            drawTimelineTrack(at: center, elapsedPct: 0, segmentCount: dial.segmentCount,
                              showsRemaining: reading.timeRemaining, ink: ink, metrics: m,
                              trackAlpha: trackAlpha, elapsedAlpha: elapsedAlpha,
                              travelPhase: phase)
        }

        for (index, used) in dial.usedPcts.enumerated() {
            let radius = hasTimeline
                ? usedRadiusTimeline(index: index, stroke: stroke, metrics: m)
                : usedRadiusWithoutTimeline(index: index, stroke: stroke, metrics: m)
            let brand = index < dial.brandColors.count ? dial.brandColors[index] : nil
            let tint = dial.authGreyed ? m.authGreyInk : (colorMode == .byLevel ? brand : nil)
            let fill = RingDialSegments.progressRange(used, showsRemaining: reading.quotaRemaining)
            let emptyTint = fill?.isEmpty != false ? tint?.withAlphaComponent(lockoutDim ? 0.22 : 0.45) : nil
            strokeFullCircle(at: center, radius: radius, color: emptyTint ?? ink.withAlphaComponent(emptyAlpha), width: stroke)
            guard let fill, !fill.isEmpty else { continue }

            let color = tint ?? ink
            let blinkOff = index < dial.blinkOff.count && dial.blinkOff[index]
            let drawn = color.withAlphaComponent((blinkOff ? 0.35 : 1) * fillAlpha * greyDim)
            strokePctArc(
                at: center,
                radius: radius,
                fromPct: fill.lowerBound,
                toPct: fill.upperBound,
                color: drawn,
                width: stroke
            )
        }

        switch ringCenter {
        case .none:
            break
        case .remaining:
            if let rem = dial.remaining, !rem.isEmpty {
                drawCenterRemaining(rem, at: center, font: m.centerFont, kern: m.centerKern,
                                    ink: ink.withAlphaComponent((lockoutDim ? 0.35 : 1) * greyDim))
            }
        case .icon:
            guard dial.showAvatar else { break }
            let last = max(dial.usedPcts.count - 1, 0)
            let innerR = hasTimeline
                ? usedRadiusTimeline(index: last, stroke: stroke, metrics: m)
                : usedRadiusWithoutTimeline(index: last, stroke: stroke, metrics: m)
            // Radial inset chosen for each mark; preserve the shared opacity (dimmed under lockout).
            let inset: CGFloat
            switch dial.avatar {
            case .cursor: inset = 0.5
            case .grok: inset = 0.5
            case .codex: inset = 0.8
            }
            let s = max(0, (innerR - stroke / 2 - inset) * 2)
            BarIcon.drawAvatar(
                dial.avatar,
                in: NSRect(x: center.x - s / 2, y: center.y - s / 2, width: s, height: s),
                ink: avatarColor,
                opacity: avatarOpacity
            )
        }
    }

    /// Clockwise pie from 12 o’clock — same angle convention as `strokePctArc` in the flipped image.
    private static func addPieRevealClip(at c: CGPoint, fraction: Double, radius: CGFloat) {
        let pct = min(max(fraction, 0), 1)
        if pct >= 0.999 { return }
        if pct <= 0.001 {
            NSBezierPath(rect: .zero).addClip()
            return
        }
        pieWedgePath(at: c, fraction: pct, radius: radius).addClip()
    }

    private static func pieWedgePath(at c: CGPoint, fraction: Double, radius: CGFloat) -> NSBezierPath {
        let startAngle = -90.0
        let endAngle = -90.0 + fraction * 360
        let path = NSBezierPath()
        path.move(to: c)
        path.line(to: NSPoint(
            x: c.x + radius * Foundation.cos(startAngle * .pi / 180),
            y: c.y + radius * Foundation.sin(startAngle * .pi / 180)
        ))
        path.appendArc(withCenter: c, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.close()
        return path
    }

    /// Wait glyph: tall glass mug (coffee-level prototype variant E) in
    /// the dial slot, lifted so the steam ink nearly touches the slot top
    /// (~1.25pt at the canonical metrics) without cropping — glass outline,
    /// clipped liquid fill, thick handle stroke, S-curve steam waves. No
    /// disk, crown, punch-out, or pie: the glyph stands
    /// on the menu-bar background and both the coffee level and the steam fall
    /// as the wait runs down (full → empty). Liquid surface sits at prototype
    /// `y = 66 − remaining × 38` (prototype liquid top 28 / bottom 66); steam
    /// falls 5 → 0 waves (`waves = round(remaining × 5)`, mirroring the
    /// prototype's `round(level / 20)` mapping; outer waves taper 22%).
    /// Prototype geometry (72 × 78 viewBox): body `M19 26 L49 26 L47 64 Q46.5 68
    /// 42 68 L26 68 Q21.5 68 21 64 Z`, handle `M48 34 C57 34 57 51 47 52`, steam
    /// centre x 33, spacing 7.5, base y 18, height 11.
    private static func drawWaitMotifLockout(
        at center: CGPoint,
        fraction: Double,
        colorMode: IconColorMode,
        metrics m: Metrics
    ) {
        let palette = WaitMotifPalette.resolve(colorMode: colorMode)
        let remaining = 1 - min(max(fraction, 0), 1)
        // Ink bbox in prototype units: x 19…59 (handle), y 7 (steam top) … 68.
        let inkW: CGFloat = 40
        let inkH: CGFloat = 61
        let inkCX: CGFloat = 39
        let inkCY: CGFloat = 37.5
        let scale = min((m.ringD - 3) / inkW, (m.height - 3.5) / inkH)
        // Lift the whole glyph until the steam ink nearly touches the slot
        // top: steam top point proto y = 18 − 11 = 7, less half its
        // 2.4-wide stroke (1.2 proto units). A 0.125pt hairline remains
        // so the waves are never cropped at the slot edge (~1.25pt lift
        // at the canonical metrics, where the steam margin was ~1.38pt).
        let steamInkTop = center.y + (7 - 1.2 - inkCY) * scale
        let lift = max(0, steamInkTop - 0.125)
        func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: center.x + (x - inkCX) * scale, y: center.y + (y - inkCY) * scale - lift)
        }

        palette.cup.setStroke()

        // Handle first, so the glass outline covers its inner joint.
        let handle = NSBezierPath()
        handle.move(to: pt(48, 34))
        handle.curve(to: pt(47, 52), controlPoint1: pt(57, 34), controlPoint2: pt(57, 51))
        handle.lineWidth = 4.2 * scale
        handle.lineCapStyle = .round
        handle.stroke()

        // Steam waves, recentred as the count falls. In Monochrome the
        // outermost waves stay grey and the inner ones turn white
        // (5: G W W W G … 1: G); by pace every wave is cup red.
        let waveCount = max(0, min(5, Int((remaining * 5).rounded())))
        if waveCount > 0 {
            let mid = CGFloat(waveCount - 1) / 2
            for i in 0..<waveCount {
                let penalty = waveCount > 1 ? abs(CGFloat(i) - mid) / mid : 0
                let h: CGFloat = 11 * (1 - penalty * 0.22)
                let x: CGFloat = 33 + (CGFloat(i) - mid) * 7.5
                let steam = NSBezierPath()
                steam.move(to: pt(x, 18))
                steam.curve(
                    to: pt(x, 18 - h),
                    controlPoint1: pt(x - 3.4, 18 - h * 0.34),
                    controlPoint2: pt(x + 3.4, 18 - h * 0.66)
                )
                steam.lineWidth = 2.4 * scale
                steam.lineCapStyle = .round
                if colorMode == .monochrome {
                    (i == 0 || i == waveCount - 1 ? palette.cup : NSColor.white).setStroke()
                }
                steam.stroke()
                palette.cup.setStroke()
            }
        }

        // Glass body: clipped liquid below the surface line, full-height glass
        // outline stroked on top so the empty part of the mug (and the handle
        // joint) stays visible at every remaining fraction.
        let body = NSBezierPath()
        body.move(to: pt(19, 26))
        body.line(to: pt(49, 26))
        body.line(to: pt(47, 64))
        body.curve(to: pt(42, 68), controlPoint1: pt(46.67, 66.67), controlPoint2: pt(45, 68))
        body.line(to: pt(26, 68))
        body.curve(to: pt(21, 64), controlPoint1: pt(23, 68), controlPoint2: pt(21.33, 66.67))
        body.close()

        if remaining > 0 {
            let surfaceY: CGFloat = 66 - CGFloat(remaining) * (66 - 28)
            NSGraphicsContext.saveGraphicsState()
            body.addClip()
            palette.coffee.setFill()
            let liquid = NSBezierPath()
            liquid.move(to: pt(15, surfaceY))
            liquid.line(to: pt(53, surfaceY))
            liquid.line(to: pt(53, 70))
            liquid.line(to: pt(15, 70))
            liquid.close()
            liquid.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        palette.cup.setStroke()
        body.lineWidth = 3.2 * scale
        body.lineJoinStyle = .round
        body.stroke()
    }

    private static func drawCodexSplit(
        _ split: CodexSplit, at center: CGPoint, reading: Reading, colorMode: IconColorMode,
        ringCenter: RingCenterContent, centerRemaining: String? = nil,
        ink: NSColor, metrics m: Metrics, lockoutDim: Bool = false
    ) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let usedR = usedRadiusTimeline(index: 0, stroke: m.singleStroke, metrics: m)
        let trackAlpha: CGFloat = lockoutDim ? 0.12 : 0.22
        let elapsedAlpha: CGFloat = lockoutDim ? 0.28 : 0.92
        let emptyAlpha: CGFloat = lockoutDim ? 0.10 : 0.18
        let fillAlpha: CGFloat = lockoutDim ? 0.32 : 1
        let avatarOpacity: CGFloat = lockoutDim ? 0.28 : 0.5

        func paint(_ period: SplitPeriod, on lobe: ClosedRange<CGFloat>, count: Int) {
            func fill(_ span: Range<Double>, radius: CGFloat, stroke: CGFloat, ink: NSColor) {
                guard !span.isEmpty else { return }
                let outer = radius + stroke / 2
                let inner = radius - stroke / 2
                func angle(_ percent: Double, radius: CGFloat) -> CGFloat {
                    // Parallel end faces offset by half the 1 pt seam gap.
                    let inset = asin(0.5 / radius)
                    let start = CGFloat(lobe.lowerBound - 90) * .pi / 180 + inset
                    let sweep = CGFloat(lobe.upperBound - lobe.lowerBound) * .pi / 180 - 2 * inset
                    return start + sweep * CGFloat(percent) / 100
                }
                let outerStart = angle(span.lowerBound, radius: outer)
                let outerEnd = angle(span.upperBound, radius: outer)
                let innerEnd = angle(span.upperBound, radius: inner)
                let path = CGMutablePath()
                path.addArc(center: center, radius: outer, startAngle: outerStart, endAngle: outerEnd, clockwise: false)
                path.addLine(to: CGPoint(x: center.x + inner * cos(innerEnd), y: center.y + inner * sin(innerEnd)))
                path.addArc(center: center, radius: inner, startAngle: innerEnd,
                            endAngle: angle(span.lowerBound, radius: inner), clockwise: true)
                path.closeSubpath()
                context.setFillColor(ink.cgColor)
                context.addPath(path)
                context.fillPath()
            }

            let elapsed = RingDialSegments.progressRange(period.elapsedPct, showsRemaining: reading.timeRemaining)
            let outerRadius = Double(m.outerR)
            let sweep = (lobe.upperBound - lobe.lowerBound) * Double.pi / 180 - 2 * asin(0.5 / outerRadius)
            let gap = 0.65 / (outerRadius * sweep) * 100
            let segment = (100 - Double(count - 1) * gap) / Double(count)
            for index in 0..<count {
                let start = Double(index) * (segment + gap)
                let end = index == count - 1 ? 100 : start + segment
                let span = start..<end
                fill(span, radius: m.outerR, stroke: m.timelineStroke, ink: ink.withAlphaComponent(trackAlpha))
                if let elapsed {
                    fill(elapsed.clamped(to: span), radius: m.outerR, stroke: m.timelineStroke,
                         ink: ink.withAlphaComponent(elapsedAlpha))
                }
            }
            let showsQuotaRemaining = period.quotaShowsRemaining ?? reading.quotaRemaining
            let quota = RingDialSegments.progressRange(period.usedPct, showsRemaining: showsQuotaRemaining)
            let tint = colorMode == .byLevel ? period.quotaColor : nil
            let emptyTint = quota?.isEmpty != false
                ? tint?.withAlphaComponent(lockoutDim ? 0.22 : 0.45)
                : nil
            fill(0..<100, radius: usedR, stroke: m.singleStroke, ink: emptyTint ?? ink.withAlphaComponent(emptyAlpha))
            if let quota {
                let quotaInk = tint ?? ink
                let drawn = period.blinkOff
                    ? quotaInk.withAlphaComponent(0.35 * fillAlpha)
                    : quotaInk.withAlphaComponent(fillAlpha)
                fill(quota, radius: usedR, stroke: m.singleStroke, ink: drawn)
            }
        }

        if let short = split.short { paint(short, on: -75...75, count: 5) }
        paint(split.weekly, on: 75...285, count: 7)
        // Two reset times cannot share the center. Timeout / remaining can occupy it
        // when requested (lockout timer); otherwise the Codex mark. Beside labels keep both.
        switch ringCenter {
        case .none:
            break
        case .remaining:
            if let rem = centerRemaining, !rem.isEmpty {
                drawCenterRemaining(rem, at: center, font: m.centerFont, kern: m.centerKern,
                                    ink: ink.withAlphaComponent(lockoutDim ? 0.35 : 1))
            }
        case .icon:
            let size = 2 * (usedR - m.singleStroke / 2 - 0.8)
            BarIcon.drawAvatar(.codex, in: CGRect(x: center.x - size / 2, y: center.y - size / 2,
                                                  width: size, height: size), ink: ink, opacity: avatarOpacity)
        }
    }

    private static func usedRadiusTimeline(index: Int, stroke: CGFloat, metrics m: Metrics) -> CGFloat {
        var r = m.outerR - m.timelineStroke / 2 - m.ringGapStroke - stroke / 2
        for _ in 0..<index { r -= stroke + m.ringGapStroke }
        return r
    }

    private static func usedRadiusWithoutTimeline(index: Int, stroke: CGFloat, metrics m: Metrics) -> CGFloat {
        var r = m.outerR - stroke / 2
        for _ in 0..<index { r -= stroke + m.ringGapStroke }
        return r
    }

    private static func drawTimelineTrack(
        at c: CGPoint, elapsedPct: Double, segmentCount: Int?, showsRemaining: Bool, ink: NSColor, metrics m: Metrics,
        trackAlpha: CGFloat = 0.22, elapsedAlpha: CGFloat = 0.92, travelPhase: Int? = nil
    ) {
        let progress = RingDialSegments.progressRange(elapsedPct, showsRemaining: showsRemaining)
        let track = ink.withAlphaComponent(trackAlpha)
        let highlight = ink.withAlphaComponent(elapsedAlpha)
        // Auth-error spinner: track only, with one highlighted segment
        // travelling clockwise (one timeline span per phase tick; a
        // twelfth of the ring when unsegmented).
        if let travelPhase {
            let spans = segmentCount.map { ElapsedRingSegmentation.spans(count: $0, radius: Double(m.outerR)) } ?? []
            if !spans.isEmpty {
                for span in spans {
                    strokePctArc(at: c, radius: m.outerR, fromPct: span.start, toPct: span.end, color: track, width: m.timelineStroke)
                }
                let span = spans[((travelPhase % spans.count) + spans.count) % spans.count]
                strokePctArc(at: c, radius: m.outerR, fromPct: span.start, toPct: span.end, color: highlight, width: m.timelineStroke)
            } else {
                strokeFullCircle(at: c, radius: m.outerR, color: track, width: m.timelineStroke)
                let step = 100.0 / 12
                let start = Double(((travelPhase % 12) + 12) % 12) * step
                strokePctArc(at: c, radius: m.outerR, fromPct: start, toPct: start + step, color: highlight, width: m.timelineStroke)
            }
            return
        }
        if let segmentCount {
            for span in ElapsedRingSegmentation.spans(count: segmentCount, radius: Double(m.outerR)) {
                strokePctArc(at: c, radius: m.outerR, fromPct: span.start, toPct: span.end, color: track, width: m.timelineStroke)
                if let progress {
                    strokePctArc(at: c, radius: m.outerR, fromPct: max(progress.lowerBound, span.start),
                                 toPct: min(progress.upperBound, span.end), color: highlight, width: m.timelineStroke)
                }
            }
            return
        }
        strokeFullCircle(at: c, radius: m.outerR, color: track, width: m.timelineStroke)
        if let progress {
            strokePctArc(at: c, radius: m.outerR, fromPct: progress.lowerBound, toPct: progress.upperBound,
                         color: highlight, width: m.timelineStroke)
        }
    }

    private static func strokeFullCircle(at c: CGPoint, radius: CGFloat, color: NSColor, width: CGFloat) {
        let path = NSBezierPath(ovalIn: NSRect(
            x: c.x - radius,
            y: c.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .butt
        path.stroke()
    }

    private static func strokePctArc(
        at c: CGPoint,
        radius: CGFloat,
        fromPct: Double,
        toPct: Double,
        color: NSColor,
        width: CGFloat
    ) {
        guard toPct > fromPct + 0.05 else { return }
        // Flipped image (y↓): 0% at 12 o'clock, progressing clockwise on screen.
        // Path angles: 0 = 3 o'clock; CCW in path space = CW on screen when flipped.
        let startAngle = -90 + fromPct * 3.6
        let endAngle = -90 + toPct * 3.6
        let path = NSBezierPath()
        path.appendArc(
            withCenter: c,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .butt
        path.stroke()
    }

    // MARK: - Labels / avatars

    private static func drawCenterRemaining(
        _ text: String,
        at c: CGPoint,
        font: NSFont,
        kern: CGFloat,
        ink: NSColor
    ) {
        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: ink,
            .kern: kern,
        ])
        let size = attributed.size()
        attributed.draw(at: NSPoint(x: c.x - size.width / 2, y: c.y - size.height / 2))
    }

    /// Negative tracking on beside labels, scaled from the 8pt dual-stack kern,
    /// plus any preview extra kern (pt between characters) for the line role.
    private static func tracking(for text: String, font: NSFont, besideKern: CGFloat, extraKern: CGFloat = 0) -> CGFloat {
        besideKern * (font.pointSize / 8) + extraKern
    }

    private static func textWidth(_ texts: [String], font: NSFont, besideKern: CGFloat, extraKern: CGFloat = 0, unitGap: CGFloat = 0) -> CGFloat {
        ceil(texts.map { text in
            let base = NSAttributedString(string: text, attributes: [
                .font: font,
                .kern: tracking(for: text, font: font, besideKern: besideKern, extraKern: extraKern),
            ]).size().width
            guard unitGap > 0 else { return base }
            let characters = Array(text)
            let boundaries = zip(characters, characters.dropFirst())
                .filter { $0.isNumber && "dhmsDHMS%".contains($1) }.count
            return base + CGFloat(boundaries) * unitGap
        }.max() ?? 0)
    }

    /// Digit font for a vertical-tag line: line 1 (and the single-unit
    /// value line) at the tag font size; line 2 at the preview second-line
    /// size under emphasize-first. Shipped look = tag size on every line.
    private static func tagLineDigitFont(lineIndex: Int, geometry: DealTagGeometry) -> NSFont {
        #if DEBUG
        if !geometry.previewSingleUnit, lineIndex > 0, geometry.previewEmphasizeFirstNumber {
            return NSFont.monospacedSystemFont(ofSize: geometry.previewSecondLineFontSize, weight: .light)
        }
        #endif
        return NSFont.monospacedSystemFont(ofSize: geometry.fontSize, weight: .light)
    }

    /// Unit-letter font for a vertical-tag line, mirroring `drawText`
    /// (true monospaced light, like the digits): at the preview unit
    /// size under emphasize-first in the two-line stack, otherwise the
    /// line's digit size.
    private static func tagUnitLetterFont(lineIndex: Int, geometry: DealTagGeometry) -> NSFont {
        #if DEBUG
        if !geometry.previewSingleUnit, geometry.previewEmphasizeFirstNumber {
            return NSFont.monospacedSystemFont(ofSize: geometry.previewUnitFontSize, weight: .thin)
        }
        #endif
        return NSFont.monospacedSystemFont(ofSize: tagLineDigitFont(lineIndex: lineIndex, geometry: geometry).pointSize, weight: .light)
    }

    /// Measured width of one vertical-tag line as drawn: digits in
    /// `digitFont`, unit letters (`dhms`, plus `%`) in `unitFont`, kern from the
    /// digit font (as in `drawText`). Tag width and side padding track
    /// the actual ink when line 2 or the unit letters draw smaller than
    /// the number size.
    private static func measuredTagLineWidth(text: String, digitFont: NSFont, unitFont: NSFont, besideKern: CGFloat, extraKern: CGFloat = 0) -> CGFloat {
        let kern = tracking(for: text, font: digitFont, besideKern: besideKern, extraKern: extraKern)
        let attributed = NSMutableAttributedString()
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            let nextIsUnit = index + 1 < characters.count && "dhmsDHMS%".contains(characters[index + 1])
            attributed.append(NSAttributedString(string: String(character), attributes: [
                .font: "dhmsDHMS%".contains(character) ? unitFont : digitFont,
                .kern: kern + (!"dhmsDHMS%".contains(character) && nextIsUnit ? digitUnitGap : 0),
            ]))
        }
        return ceil(attributed.size().width)
    }

    /// Extra space between the last digit and the unit letter (or `%`),
    /// shared by every Rings beside print: lockout stack, deal values
    /// (`28 M`, `01 D`) and percents (`38 %`) alike.
    static let digitUnitGap: CGFloat = 1.2
    /// Monochrome print shades as white × alpha: `.template` rendering
    /// discards RGB, so alpha is the only shade that survives (on a dark
    /// bar white@0.62 reads as `#9e9e9e`). Units and leading zeros share
    /// that lighter grey in Monochrome.
    static let monochromeUnitInk = NSColor.white.withAlphaComponent(0.62)
    static let monochromeZeroInk = NSColor.white.withAlphaComponent(0.62)
    /// Main FREE-tag green for deal unit letters in Color mode (the
    /// `FREE` tag fill, `Metrics.dealVerticalTagInk` / `dealBesideInk`).
    static let dealUnitColorInk = NSColor(srgbRed: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255, alpha: 1)
    /// Leading-zero grey in Color mode (the Monochrome unit shade).
    static let zeroColorInk = NSColor(srgbRed: 0x9e / 255, green: 0x9e / 255, blue: 0x9e / 255, alpha: 1)

    /// Deal unit-letter ink for the mode: the main tag green `#2db84e`
    /// in Color, the `#9e9e9e` alpha shade in Monochrome.
    static func dealUnitInk(colorMode: IconColorMode) -> NSColor {
        colorMode == .monochrome ? monochromeUnitInk : dealUnitColorInk
    }

    /// Deal leading-zero ink for the mode: `#9e9e9e` in Color, its
    /// white@0.62 alpha equivalent in Monochrome (the Monochrome
    /// unit shade).
    static func dealZeroInk(colorMode: IconColorMode) -> NSColor {
        colorMode == .monochrome ? monochromeZeroInk : zeroColorInk
    }

    /// `color` with its alpha multiplied by `factor` (clamped). Unlike
    /// `withAlphaComponent` alone — which replaces alpha and would wipe
    /// the Monochrome alpha shades at a preview opacity of 1.
    static func alphaScaled(_ color: NSColor, _ factor: CGFloat) -> NSColor {
        color.withAlphaComponent(color.alphaComponent * min(max(factor, 0), 1))
    }

    /// Gap between adjacent flip digit cards (pt).
    private static let flipCardGap: CGFloat = 1
    /// Gap between side-by-side flip values (pt), preview-adjustable.
    private static func flipSegmentGap(geometry: DealTagGeometry) -> CGFloat {
        min(max(geometry.previewFlipSegmentGap, 0), 24)
    }
    /// Digit-card height as a multiple of the digit font size.
    private static let flipCardHeightFactor: CGFloat = 1.08
    /// Gap between a column's digit cards and its unit label (pt),
    /// preview-adjustable.
    private static func flipUnitGap(geometry: DealTagGeometry) -> CGFloat {
        min(max(geometry.previewFlipUnitGap, 0), 8)
    }

    private static func flipDigitPrefix(_ text: String) -> String {
        String(text.prefix(while: { $0.isNumber }))
    }

    /// `text` with its numeric prefix padded to two digits (`4d` → `04d`)
    /// when the preview asks for it; untouched otherwise.
    private static func flipPaddedLine(_ text: String, geometry: DealTagGeometry) -> String {
        guard geometry.previewPadZeros else { return text }
        let prefix = flipDigitPrefix(text)
        guard !prefix.isEmpty, prefix.count < 2, let value = Int(prefix) else { return text }
        return (value < 10 ? "0" : "") + text
    }

    /// Set-level zero padding for a stacked tag print: pad every line
    /// (`flipPaddedLine`) — unless every line is already a single digit
    /// (`1d` / `4h`), when the zeros align nothing and each line prints
    /// its one digit (`1D` / `4H`). One mixed line (a value ≥ 10) keeps
    /// padding for the whole stack; a lone line always pads. Drawing
    /// and width measurement both go through here so the tag hugs the
    /// printed lines.
    private static func flipPaddedLines(_ texts: [String], geometry: DealTagGeometry) -> [String] {
        guard geometry.previewPadZeros, texts.count > 1,
              texts.allSatisfy({ flipDigitPrefix($0).count == 1 })
        else { return texts.map { flipPaddedLine($0, geometry: geometry) } }
        return texts
    }

    /// True when `padded` gained its leading zero from padding (not a real
    /// zero already in `raw`), so only that placeholder greys out.
    private static func flipAddedLeadingZero(padded: String, raw: String) -> Bool {
        padded.hasPrefix("0") && flipDigitPrefix(raw).count < flipDigitPrefix(padded).count
    }

    /// Flip digit face: the beside-quota font (monospaced digits, light)
    /// at the requested size, so the value reads as the same font as the
    /// used/elapsed readings next to it.
    private static func flipDigitFont(size: CGFloat, geometry: DealTagGeometry) -> NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: size, weight: .light)
    }

    /// Width of a flip-card line as `drawFlipTagLine` lays it out: glyph
    /// advances + kern between characters + a card gap between digits.
    private static func measuredFlipTagLineWidth(text: String, digitFont: NSFont, unitFont: NSFont, besideKern: CGFloat, extraKern: CGFloat = 0) -> CGFloat {
        let kern = tracking(for: text, font: digitFont, besideKern: besideKern, extraKern: extraKern)
        var width: CGFloat = 0
        var previousWasDigit = false
        for (index, character) in text.enumerated() {
            let isUnit = "dhms".contains(character)
            let font = isUnit ? unitFont : digitFont
            let glyphWidth = ceil(NSAttributedString(string: String(character), attributes: [.font: font]).size().width)
            if index > 0 {
                width += kern + (!isUnit && previousWasDigit ? flipCardGap : 0)
            }
            width += glyphWidth
            previousWasDigit = !isUnit
        }
        return ceil(width)
    }

    /// Draws one tag line flip-calendar style: every digit on its own
    /// simple card box (picked colour, no border, no seam line — the
    /// box fill is a transparency gradient, opaque at the card middle
    /// and fading out toward the edges, which is the only flip cue),
    /// unit letters as plain text after the last card.
    /// Returns the drawn width (see `measuredFlipTagLineWidth`).
    private static func drawFlipTagLine(
        text: String,
        rawText: String,
        x: CGFloat,
        midY: CGFloat,
        digitFont: NSFont,
        unitFont: NSFont,
        digitInk: NSColor,
        zeroInk: NSColor,
        unitInk: NSColor,
        boxInk: NSColor,
        besideKern: CGFloat,
        extraKern: CGFloat = 0,
        gradientStrength: CGFloat = 1,
        gradientSpread: CGFloat = 0.5,
        gradientFlipped: Bool = false
    ) -> CGFloat {
        let kern = tracking(for: text, font: digitFont, besideKern: besideKern, extraKern: extraKern)
        let dimLeadingZero = flipAddedLeadingZero(padded: text, raw: rawText)
        let cellHeight = digitFont.pointSize * flipCardHeightFactor
        var cursor = x
        var previousWasDigit = false
        for (index, character) in text.enumerated() {
            let isUnit = "dhms".contains(character)
            let font = isUnit ? unitFont : digitFont
            if index > 0 {
                cursor += kern + (!isUnit && previousWasDigit ? flipCardGap : 0)
            }
            if isUnit {
                let glyph = NSAttributedString(string: String(character), attributes: [
                    .font: font, .foregroundColor: unitInk,
                ])
                let glyphSize = glyph.size()
                glyph.draw(at: NSPoint(x: cursor, y: midY - glyphSize.height / 2))
                cursor += ceil(glyphSize.width)
            } else {
                let cellWidth = ceil(NSAttributedString(string: String(character), attributes: [.font: font]).size().width)
                let cell = NSRect(x: cursor, y: midY - cellHeight / 2, width: cellWidth, height: cellHeight)
                let cellPath = NSBezierPath(roundedRect: cell, xRadius: 1.2, yRadius: 1.2)
                // The box fill itself is the gradient: an opacity factor
                // of `strength` at the card middle, reaching the far
                // stop at `gradientSpread` (fraction of the card height)
                // either side — 0.5 reaches the edges. Normal mode fades
                // to transparent there; flipped mode rises to full box
                // opacity instead. No solid fill under it.
                let strength = min(max(gradientStrength, 0), 1)
                let halfSpread = min(max(gradientSpread, 0.02), 0.5)
                /// Opacity factor at normalised height `y` (0 = bottom
                /// edge, 1 = top): `strength` at the middle, `far` at
                /// and beyond ±`halfSpread` from it.
                func gradientFactor(at y: CGFloat) -> CGFloat {
                    let t = min(abs(y - 0.5) / halfSpread, 1)
                    let far: CGFloat = gradientFlipped ? 1 : 0
                    return strength + (far - strength) * t
                }
                let boxSRGB = boxInk.usingColorSpace(.sRGB) ?? boxInk
                let boxAlpha = boxSRGB.alphaComponent
                if boxAlpha * max(strength, gradientFlipped ? 1 : 0) > 0.001 {
                    func boxColor(_ alpha: CGFloat) -> CGColor {
                        NSColor(
                            srgbRed: boxSRGB.redComponent,
                            green: boxSRGB.greenComponent,
                            blue: boxSRGB.blueComponent,
                            alpha: alpha
                        ).cgColor
                    }
                    let midAlpha = boxAlpha * strength
                    let edgeAlpha = boxAlpha * (gradientFlipped ? 1 : 0)
                    NSGraphicsContext.saveGraphicsState()
                    cellPath.addClip()
                    if let gradient = CGGradient(
                        colorsSpace: CGColorSpaceCreateDeviceRGB(),
                        colors: [
                            boxColor(edgeAlpha),
                            boxColor(edgeAlpha),
                            boxColor(midAlpha),
                            boxColor(edgeAlpha),
                            boxColor(edgeAlpha),
                        ] as CFArray,
                        locations: [0, 0.5 - halfSpread, 0.5, 0.5 + halfSpread, 1]
                    ), let cgContext = NSGraphicsContext.current?.cgContext {
                        cgContext.drawLinearGradient(
                            gradient,
                            start: NSPoint(x: cell.minX, y: cell.minY),
                            end: NSPoint(x: cell.minX, y: cell.maxY),
                            options: []
                        )
                    }
                    NSGraphicsContext.restoreGraphicsState()
                }
                let ink = dimLeadingZero && index == 0 ? zeroInk : digitInk
                let glyphSize = NSAttributedString(string: String(character), attributes: [.font: font]).size()
                let glyphPoint = NSPoint(
                    x: cursor + (cellWidth - glyphSize.width) / 2,
                    y: midY - glyphSize.height / 2
                )
                if gradientFlipped {
                    // The glyph takes the box's vertical gradient in
                    // step: drawn in ~0.5pt horizontal strips, each at
                    // `gradientFactor` for its height within the cell.
                    let strips = max(1, Int(cell.height * 2))
                    for strip in 0..<strips {
                        let y0 = cell.minY + cell.height * CGFloat(strip) / CGFloat(strips)
                        let stripH = cell.height / CGFloat(strips)
                        let factor = gradientFactor(at: (y0 + stripH / 2 - cell.minY) / cell.height)
                        guard factor > 0.001 else { continue }
                        let stripInk = ink.withAlphaComponent(ink.alphaComponent * factor)
                        let stripGlyph = NSAttributedString(string: String(character), attributes: [
                            .font: font, .foregroundColor: stripInk,
                        ])
                        NSGraphicsContext.saveGraphicsState()
                        NSRect(x: cell.minX, y: y0, width: cell.width, height: stripH).clip()
                        stripGlyph.draw(at: glyphPoint)
                        NSGraphicsContext.restoreGraphicsState()
                    }
                } else {
                    let glyph = NSAttributedString(string: String(character), attributes: [
                        .font: font, .foregroundColor: ink,
                    ])
                    glyph.draw(at: glyphPoint)
                }
                cursor += cellWidth
            }
            previousWasDigit = !isUnit
        }
        return cursor - x
    }

    /// Text inks for the flip layouts, mirroring the upright preview rules
    /// (picked colours, contour tag-colour override) plus the zero ink
    /// and the flipper box ink (picked colour at its own opacity; the
    /// contour override does not apply — the box is its own picked fill).
    private static func flipPreviewInks(geometry: DealTagGeometry, mainInk: NSColor) -> (text: NSColor, unit: NSColor, zero: NSColor, box: NSColor) {
        let textOpacity = min(max(geometry.previewTextOpacity, 0), 1)
        let contourUsesTagColor = geometry.renderMode == .contour && geometry.contourTextUsesTagColor
        let textInk = contourUsesTagColor
            ? mainInk.withAlphaComponent(textOpacity)
            : NSColor(
                srgbRed: min(max(geometry.previewTextColorRed, 0), 1),
                green: min(max(geometry.previewTextColorGreen, 0), 1),
                blue: min(max(geometry.previewTextColorBlue, 0), 1),
                alpha: textOpacity
            )
        let unitInk = contourUsesTagColor
            ? mainInk.withAlphaComponent(textOpacity)
            : NSColor(
                srgbRed: min(max(geometry.previewUnitTextColorRed, 0), 1),
                green: min(max(geometry.previewUnitTextColorGreen, 0), 1),
                blue: min(max(geometry.previewUnitTextColorBlue, 0), 1),
                alpha: min(max(geometry.previewUnitTextOpacity, 0), 1)
            )
        let zeroOpacity = min(max(geometry.previewZeroTextOpacity, 0), 1)
        let zeroInk = contourUsesTagColor
            ? mainInk.withAlphaComponent(zeroOpacity)
            : NSColor(
                srgbRed: min(max(geometry.previewZeroTextColorRed, 0), 1),
                green: min(max(geometry.previewZeroTextColorGreen, 0), 1),
                blue: min(max(geometry.previewZeroTextColorBlue, 0), 1),
                alpha: zeroOpacity
            )
        let boxInk = NSColor(
            srgbRed: min(max(geometry.previewFlipperBoxColorRed, 0), 1),
            green: min(max(geometry.previewFlipperBoxColorGreen, 0), 1),
            blue: min(max(geometry.previewFlipperBoxColorBlue, 0), 1),
            alpha: min(max(geometry.previewFlipperBoxOpacity, 0), 1)
        )
        return (textInk, unitInk, zeroInk, boxInk)
    }

    /// One flip column: digit cards on top, unit label below in caps.
    /// In single-unit mode the two lines form one column; otherwise each
    /// `04d`-style line splits at its numeric prefix.
    private struct FlipColumnSegment {
        var digits: String
        var rawDigits: String
        var unit: String
    }

    private static func flipColumnSegments(paddedLines: [String], rawLines: [String], geometry: DealTagGeometry) -> [FlipColumnSegment] {
        if geometry.previewSingleUnit, paddedLines.count >= 2 {
            let unitIdx = geometry.previewUnitFirst ? 0 : 1
            let valueIdx = 1 - unitIdx
            return [FlipColumnSegment(
                digits: paddedLines[valueIdx],
                rawDigits: valueIdx < rawLines.count ? rawLines[valueIdx] : paddedLines[valueIdx],
                unit: paddedLines[unitIdx].uppercased()
            )]
        }
        return paddedLines.enumerated().map { index, line in
            let digits = flipDigitPrefix(line)
            var unit = String(line.dropFirst(digits.count)).uppercased()
            if geometry.previewMotifPlainValues, geometry.previewMotifShortUnits,
               let first = unit.first {
                // Short-unit expansion (`h`/`hr` → `HR`); already-expanded
                // units map to themselves by their first letter.
                unit = ["D": "DAY", "H": "HR", "M": "MIN", "S": "SEC"][String(first)] ?? unit
            }
            return FlipColumnSegment(
                digits: digits,
                rawDigits: index < rawLines.count ? flipDigitPrefix(rawLines[index]) : digits,
                unit: unit
            )
        }
    }

    /// Shared column layout: every segment at the same digit size and the
    /// same unit size, scaled down together when the block would exceed
    /// `maxBlockH` so the columns always fit their tag.
    private struct FlipColumnMetrics {
        var digitFont: NSFont
        var unitFont: NSFont
        var cardH: CGFloat
        var blockH: CGFloat
        var columnWidths: [CGFloat]
    }

    private static func flipColumnMetrics(paddedLines: [String], geometry: DealTagGeometry, metrics m: Metrics, maxBlockH: CGFloat) -> FlipColumnMetrics {
        var digitSize = geometry.fontSize
        var unitSize = geometry.previewUnitFontSize
        let naturalBlockH = digitSize * flipCardHeightFactor + flipUnitGap(geometry: geometry) + unitSize * 1.15
        if naturalBlockH > maxBlockH, maxBlockH > 0 {
            let scale = max(0.45, maxBlockH / naturalBlockH)
            digitSize *= scale
            unitSize *= scale
        }
        let digitFont = flipDigitFont(size: digitSize, geometry: geometry)
        let unitFont = NSFont.monospacedDigitSystemFont(ofSize: unitSize, weight: .medium)
        let cardH = digitSize * flipCardHeightFactor
        let segments = flipColumnSegments(paddedLines: paddedLines, rawLines: paddedLines, geometry: geometry)
        let widths = segments.map { segment -> CGFloat in
            let digitsW: CGFloat = segment.digits.isEmpty ? 0
                : measuredFlipTagLineWidth(
                    text: segment.digits, digitFont: digitFont, unitFont: unitFont,
                    besideKern: m.besideKern, extraKern: geometry.previewValueExtraKern
                )
            let unitW: CGFloat = segment.unit.isEmpty ? 0
                : textWidth([segment.unit], font: unitFont, besideKern: m.besideKern,
                            extraKern: geometry.previewUnitExtraKern)
            return max(digitsW, unitW)
        }
        return FlipColumnMetrics(
            digitFont: digitFont,
            unitFont: unitFont,
            cardH: cardH,
            blockH: cardH + flipUnitGap(geometry: geometry) + unitSize * 1.15,
            columnWidths: widths
        )
    }

    /// Draws one column (digit cards, caps unit centred below) with its
    /// top at `topY` and horizontal centre at `centreX`.
    private static func drawFlipColumn(
        segment: FlipColumnSegment,
        centreX: CGFloat,
        topY: CGFloat,
        cols: FlipColumnMetrics,
        inks: (text: NSColor, unit: NSColor, zero: NSColor, box: NSColor),
        besideKern: CGFloat,
        geometry: DealTagGeometry
    ) {
        if !segment.digits.isEmpty {
            let digitsW = measuredFlipTagLineWidth(
                text: segment.digits, digitFont: cols.digitFont, unitFont: cols.unitFont,
                besideKern: besideKern, extraKern: geometry.previewValueExtraKern
            )
            _ = drawFlipTagLine(
                text: segment.digits,
                rawText: segment.rawDigits,
                x: centreX - digitsW / 2, midY: topY + cols.cardH / 2,
                digitFont: cols.digitFont, unitFont: cols.unitFont,
                digitInk: inks.text, zeroInk: inks.zero, unitInk: inks.unit, boxInk: inks.box,
                besideKern: besideKern, extraKern: geometry.previewValueExtraKern,
                gradientStrength: geometry.previewFlipperGradientStrength,
                gradientSpread: geometry.previewFlipperGradientSpread,
                gradientFlipped: geometry.previewFlipperGradientFlipped
            )
        }
        if !segment.unit.isEmpty {
            let kern = tracking(for: segment.unit, font: cols.unitFont, besideKern: besideKern,
                                extraKern: geometry.previewUnitExtraKern)
            let attributed = NSAttributedString(string: segment.unit, attributes: [
                .font: cols.unitFont, .foregroundColor: inks.unit, .kern: kern,
            ])
            let size = attributed.size()
            let unitLineH = cols.unitFont.pointSize * 1.15
            attributed.draw(at: NSPoint(
                x: centreX - (size.width - kern) / 2,
                y: topY + cols.cardH + flipUnitGap(geometry: geometry) + (unitLineH - size.height) / 2
            ))
        }
    }

    /// Flip columns for the upright and motif layouts (sideways tags draw
    /// their own in `drawSidewaysDealTag`): side by side right of the
    /// motif, or stacked and centred in the upright tag.
    private static func drawFlipTagColumns(
        rawLines: [String],
        paddedLines: [String],
        textX: CGFloat,
        textWidth: CGFloat,
        tagHeight: CGFloat,
        midY: CGFloat,
        geometry: DealTagGeometry,
        metrics m: Metrics,
        mainInk: NSColor
    ) {
        let segments = flipColumnSegments(paddedLines: paddedLines, rawLines: rawLines, geometry: geometry)
        guard !segments.isEmpty else { return }
        let isMotif = geometry.previewFlipLayout == .motifLeft
        let availablePerColumn: CGFloat = isMotif
            ? m.height - 2
            : (tagHeight - 4 - CGFloat(max(0, segments.count - 1)) * 2) / CGFloat(segments.count)
        let cols = flipColumnMetrics(paddedLines: paddedLines, geometry: geometry, metrics: m, maxBlockH: availablePerColumn)
        let inks = flipPreviewInks(geometry: geometry, mainInk: mainInk)
        let valueScale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
        let textRaise = geometry.previewMatchReadingRows ? 0 : geometry.extraTextRaise
        if isMotif {
            let totalW = cols.columnWidths.map { $0 * valueScale }.reduce(0, +)
                + flipSegmentGap(geometry: geometry) * CGFloat(max(0, segments.count - 1))
            let startX: CGFloat
            switch geometry.previewTextAlignment {
            case .left: startX = textX + geometry.sidePadding
            case .centre: startX = textX + (textWidth - totalW) / 2
            case .right: startX = textX + textWidth - totalW - geometry.sidePadding
            }
            var cursor = startX + geometry.previewContentHorizontalOffset
            let topY = midY - textRaise + geometry.previewTextVerticalOffset - cols.blockH / 2
            for (index, segment) in segments.enumerated() {
                let effW = cols.columnWidths[index] * valueScale
                let centreX = cursor + effW / 2
                withHorizontalScale(valueScale, centreX: centreX) {
                    drawFlipColumn(segment: segment, centreX: centreX, topY: topY, cols: cols,
                                   inks: inks, besideKern: m.besideKern, geometry: geometry)
                }
                cursor += effW + flipSegmentGap(geometry: geometry)
            }
        } else {
            let totalH = CGFloat(segments.count) * cols.blockH + CGFloat(max(0, segments.count - 1)) * 2
            var topY = midY - textRaise + geometry.previewTextVerticalOffset - totalH / 2
            for (index, segment) in segments.enumerated() {
                let effW = cols.columnWidths[index] * valueScale
                let alignedCentreX: CGFloat
                switch geometry.previewTextAlignment {
                case .left: alignedCentreX = textX + geometry.sidePadding + effW / 2
                case .centre: alignedCentreX = textX + textWidth / 2
                case .right: alignedCentreX = textX + textWidth - geometry.sidePadding - effW / 2
                }
                let centreX = alignedCentreX + geometry.previewContentHorizontalOffset
                withHorizontalScale(valueScale, centreX: centreX) {
                    drawFlipColumn(segment: segment, centreX: centreX, topY: topY, cols: cols,
                                   inks: inks, besideKern: m.besideKern, geometry: geometry)
                }
                topY += cols.blockH + 2
            }
        }
    }

    /// Total squeezed width of the sideways columns plus the gaps between.
    private static func flipSidewaysContentWidth(lines: [String], geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        let cols = flipColumnMetrics(paddedLines: lines, geometry: geometry, metrics: m,
                                     maxBlockH: flipSidewaysMaxTagHeight(geometry: geometry, metrics: m) - 3)
        let valueScale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
        let columnsW = cols.columnWidths.map { $0 * valueScale }.reduce(0, +)
        return columnsW + flipSegmentGap(geometry: geometry) * CGFloat(max(0, cols.columnWidths.count - 1))
    }

    /// Width kept clear on the apex side of a sideways tag: the full
    /// shoulder drop (the slant the first/last column would otherwise
    /// cross) plus side padding and a small margin, so every value sits
    /// fully inside the tag. The tag width reserves it and the drawing
    /// centres the columns in what remains.
    private static func flipSidewaysApexReserve(blockH: CGFloat, geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        let tagH = flipSidewaysTagHeight(blockH: blockH, geometry: geometry, metrics: m)
        return verticalTagShoulderDrop(w: tagH, geometry: geometry) + geometry.sidePadding + 1.5
    }

    /// Tallest a sideways tag may grow (pt): the preview cap, never over
    /// the beside-row height. The short default leaves headroom above and
    /// below the main tag for the back copy fanned at the full ~12°.
    private static func flipSidewaysMaxTagHeight(geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        min(m.height - 1.5, max(6, geometry.previewSidewaysTagMaxHeight))
    }

    /// Sideways tag height for a column block: the block plus 3 pt (1.5 pt
    /// breathing room top and bottom), capped by
    /// `flipSidewaysMaxTagHeight`.
    private static func flipSidewaysTagHeight(blockH: CGFloat, geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        min(flipSidewaysMaxTagHeight(geometry: geometry, metrics: m), blockH + 3)
    }

    /// Outline of a sideways tag (apex at the layout's side, punched hole
    /// near it) at `x`/`midY` with width `w` and height `tagH`.
    private static func flipSidewaysOutline(x: CGFloat, midY: CGFloat, w: CGFloat, tagH: CGFloat, geometry: DealTagGeometry) -> [NSPoint] {
        let apexLeft = geometry.previewFlipLayout == .apexLeft
        let top = midY - tagH / 2
        let bottom = midY + tagH / 2
        let drop = verticalTagShoulderDrop(w: tagH, geometry: geometry)
        let corners: [NSPoint] = apexLeft
            ? [NSPoint(x: x, y: midY),
               NSPoint(x: x + drop, y: top),
               NSPoint(x: x + w, y: top),
               NSPoint(x: x + w, y: bottom),
               NSPoint(x: x + drop, y: bottom)]
            : [NSPoint(x: x + w, y: midY),
               NSPoint(x: x + w - drop, y: top),
               NSPoint(x: x, y: top),
               NSPoint(x: x, y: bottom),
               NSPoint(x: x + w - drop, y: bottom)]
        return roundedPolygonOutline(corners, cornerRadius: geometry.cornerRadius)
    }

    /// Punched-hole centre of a sideways tag, near its apex.
    private static func flipSidewaysHolePoint(x: CGFloat, midY: CGFloat, w: CGFloat, tagH: CGFloat, geometry: DealTagGeometry) -> NSPoint {
        let drop = verticalTagShoulderDrop(w: tagH, geometry: geometry)
        let apexLeft = geometry.previewFlipLayout == .apexLeft
        return NSPoint(x: apexLeft ? x + drop * 0.45 : x + w - drop * 0.45, y: midY)
    }

    /// Back-tag fan angle for a sideways tag: the full configured angle
    /// (~12°, like the upright tag). The sideways tag is held short
    /// (`flipSidewaysMaxTagHeight`) so the fan has headroom to peek out
    /// above/below the main tag; for very wide tags the far corner can
    /// still reach the row edge at 12° — lower the cap or angle to taste.
    private static func flipSidewaysBackAngleDegrees(geometry: DealTagGeometry, w: CGFloat, tagH: CGFloat) -> CGFloat {
        guard w > 0, abs(geometry.backTagAngleDegrees) > 0.01 else { return 0 }
        return geometry.backTagAngleDegrees
    }

    /// Horizontal space the fanned motif pair occupies: the bounding box
    /// of both copies rotated overall ± `backTagAngleDegrees` about the
    /// shared near-apex pivot (the punched hole), plus 1pt breathing room.
    /// `centreOffsetX` shifts the drawn motif so that rotated box lands
    /// centred in the reserved width (0 when the fan is symmetric, i.e.
    /// no overall rotation).
    private static func flipMotifBounds(geometry: DealTagGeometry) -> (width: CGFloat, centreOffsetX: CGFloat) {
        let motifW = motifTagWidth(geometry: geometry)
        let motifH = motifTagHeight(geometry: geometry)
        let drop = verticalTagShoulderDrop(w: motifW, geometry: geometry)
        let pivot = NSPoint(x: motifW / 2, y: drop * 0.6)
        let outline = verticalTagOutline(
            x: 0, w: motifW, top: 0, bottom: motifH,
            shoulderDrop: drop, cornerRadius: geometry.cornerRadius
        )
        var minX = CGFloat.greatestFiniteMagnitude
        var maxX = -minX
        let overall = geometry.previewMotifOverallRotation
        for degrees in [overall + geometry.backTagAngleDegrees, overall - geometry.backTagAngleDegrees] {
            for point in verticalTagRotatedOutline(outline, pivot: pivot, degrees: degrees) {
                minX = min(minX, point.x)
                maxX = max(maxX, point.x)
            }
        }
        return (ceil(maxX - minX) + 1, motifW / 2 - (minX + maxX) / 2)
    }

    private static func flipMotifReservedWidth(geometry: DealTagGeometry) -> CGFloat {
        flipMotifBounds(geometry: geometry).width
    }

    /// Gap between the motif tag pair and the values beside it (pt),
    /// preview-adjustable.
    private static func flipMotifGap(geometry: DealTagGeometry) -> CGFloat {
        min(max(geometry.previewMotifGap, 0), 20)
    }

    /// Size of the motif tag (pt), preview-adjustable.
    private static func motifTagWidth(geometry: DealTagGeometry) -> CGFloat {
        min(max(geometry.previewMotifWidth, 6), 24)
    }

    private static func motifTagHeight(geometry: DealTagGeometry) -> CGFloat {
        min(max(geometry.previewMotifHeight, 10), 32)
    }

    /// Digit font for the motif plain values: the beside quota readings'
    /// font when matching them (`previewMatchReadingRows`), otherwise the
    /// preview digit size + weight in the true monospaced font (the shipped
    /// motif look, matching the lockout/deal timeout prints).
    private static func motifPlainDigitFont(geometry: DealTagGeometry, metrics m: Metrics) -> NSFont {
        if geometry.previewMatchReadingRows { return m.dualFont }
        return NSFont.monospacedSystemFont(
            ofSize: min(max(geometry.previewMotifDigitSize, 3), 20),
            weight: geometry.previewMotifDigitWeight.nsFontWeight
        )
    }

    /// Extra digit kern for the motif plain values: none when matching
    /// the beside quota readings (their kern applies as-is).
    private static func motifPlainDigitExtraKern(geometry: DealTagGeometry) -> CGFloat {
        geometry.previewMatchReadingRows ? 0 : geometry.previewValueExtraKern
    }

    /// Unit-cap font for the motif plain values: preview size + weight,
    /// true monospaced like the digits.
    private static func motifUnitFont(geometry: DealTagGeometry) -> NSFont {
        NSFont.monospacedSystemFont(
            ofSize: geometry.previewUnitFontSize,
            weight: geometry.previewMotifUnitWeight.nsFontWeight
        )
    }

    /// Width of a plain (no-card) digit string as drawn by
    /// `drawMotifPlainColumns`: per-glyph advances + kern between digits.
    private static func plainMotifDigitsWidth(text: String, font: NSFont, besideKern: CGFloat, extraKern: CGFloat = 0) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let kern = tracking(for: text, font: font, besideKern: besideKern, extraKern: extraKern)
        var width: CGFloat = 0
        for (index, character) in text.enumerated() {
            if index > 0 { width += kern }
            width += ceil(NSAttributedString(string: String(character), attributes: [.font: font]).size().width)
        }
        return width
    }

    /// Horizontal space between adjacent plain motif columns: the flip
    /// segment gap, widened to fit the colon (plus its side gaps) when
    /// the colon separator is on.
    private static func motifPlainInterColumnSpace(geometry: DealTagGeometry, digitFont: NSFont) -> CGFloat {
        let segGap = flipSegmentGap(geometry: geometry)
        guard geometry.previewMotifColon else { return segGap }
        let colonW = ceil(NSAttributedString(string: ":", attributes: [.font: digitFont]).size().width)
        let colonGap = min(max(geometry.previewMotifColonGap, 0), 8)
        return max(segGap, colonW + 2 * colonGap)
    }

    /// Motif plain values stacked in rows (the shipped two-value look):
    /// row centres sit on the beside readings (`midY ± dualLineOffset`,
    /// Used above, Elapsed below), each row drawing its digits then its
    /// single unit letter inline — digit font for both, the letter in the
    /// first-letter ink. Rows start at
    /// the same x. Added leading zeros fade like the column layout.
    private static func drawMotifStackedRows(
        segments: [FlipColumnSegment],
        x: CGFloat,
        midY: CGFloat,
        geometry: DealTagGeometry,
        colorMode: IconColorMode,
        metrics m: Metrics,
        mainInk: NSColor
    ) {
        let inks = flipPreviewInks(geometry: geometry, mainInk: mainInk)
        let digitFont = motifPlainDigitFont(geometry: geometry, metrics: m)
        let digitExtraKern = motifPlainDigitExtraKern(geometry: geometry)
        let digitInk = geometry.previewMatchReadingRows ? mainInk : inks.text
        let unitLetterInk = alphaScaled(dealUnitInk(colorMode: colorMode), geometry.previewMotifUnitFirstLetterOpacity)
        let kern = tracking(for: "00", font: digitFont, besideKern: m.besideKern, extraKern: digitExtraKern)
        var cursorX = x + flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry)
            + geometry.previewContentHorizontalOffset
        let rowStep = m.dualLineOffset * 2
        let firstCentreY = midY - rowStep * CGFloat(segments.count - 1) / 2 + geometry.previewTextVerticalOffset
        for (rowIndex, segment) in segments.enumerated() {
            let centreY = firstCentreY + rowStep * CGFloat(rowIndex)
            let dimZero = flipAddedLeadingZero(padded: segment.digits, raw: segment.rawDigits)
            for (index, character) in segment.digits.enumerated() {
                if index > 0 { cursorX += kern }
                let ink = index == 0 && dimZero ? dealZeroInk(colorMode: colorMode) : digitInk
                let glyph = NSAttributedString(string: String(character), attributes: [
                    .font: digitFont, .foregroundColor: ink,
                ])
                let glyphSize = glyph.size()
                glyph.draw(at: NSPoint(x: cursorX, y: centreY - glyphSize.height / 2))
                cursorX += ceil(glyphSize.width)
            }
            if let letter = segment.unit.first {
                if !segment.digits.isEmpty { cursorX += kern + digitUnitGap }
                let glyph = NSAttributedString(string: String(letter), attributes: [
                    .font: digitFont, .foregroundColor: unitLetterInk,
                ])
                let glyphSize = glyph.size()
                glyph.draw(at: NSPoint(x: cursorX, y: centreY - glyphSize.height / 2))
                cursorX += ceil(glyphSize.width)
            }
            cursorX = x + flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry)
                + geometry.previewContentHorizontalOffset
        }
    }

    /// Motif plain values: side-by-side columns drawn exactly like the
    /// beside quota readings — 10pt light monospaced digits (added
    /// leading zero faded) centred on the top reading row, with the
    /// short unit caps below in tag green — the unit's first letter in
    /// its own (default full-strength) ink. No flipper boxes. When
    /// `previewMatchReadingRows` is off the digits instead take the
    /// preview digit size/weight/ink/kern and the units stack below
    /// them by the value–unit gap rather than snapping to the lower row.
    private static func drawMotifPlainColumns(
        rawLines: [String],
        paddedLines: [String],
        x: CGFloat,
        midY: CGFloat,
        geometry: DealTagGeometry,
        colorMode: IconColorMode,
        metrics m: Metrics,
        mainInk: NSColor
    ) {
        let segments = flipColumnSegments(paddedLines: paddedLines, rawLines: rawLines, geometry: geometry)
        guard !segments.isEmpty else { return }
        if geometry.previewMotifStackedRows, segments.count > 1 {
            drawMotifStackedRows(
                segments: segments, x: x, midY: midY,
                geometry: geometry, colorMode: colorMode, metrics: m, mainInk: mainInk
            )
            return
        }
        let inks = flipPreviewInks(geometry: geometry, mainInk: mainInk)
        let digitFont = motifPlainDigitFont(geometry: geometry, metrics: m)
        let digitExtraKern = motifPlainDigitExtraKern(geometry: geometry)
        // Matching the quota readings: digits take their ink too;
        // otherwise the picked text ink (with the added zero still
        // faded by its own controls).
        let digitInk = geometry.previewMatchReadingRows ? mainInk : inks.text
        let unitFont = motifUnitFont(geometry: geometry)
        let unitInk = alphaScaled(dealUnitInk(colorMode: colorMode), geometry.previewUnitTextOpacity)
        let unitFirstLetterInk = alphaScaled(dealUnitInk(colorMode: colorMode), geometry.previewMotifUnitFirstLetterOpacity)
        var cursorX = x + flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry)
            + geometry.previewContentHorizontalOffset
        let digitMidY = midY - m.dualLineOffset + geometry.previewTextVerticalOffset
        let digitLineH = digitFont.pointSize * 1.15
        let unitLineH = unitFont.pointSize * 1.15
        for (segmentIndex, segment) in segments.enumerated() {
            let digitsW = plainMotifDigitsWidth(
                text: segment.digits, font: digitFont,
                besideKern: m.besideKern, extraKern: digitExtraKern
            )
            let unitW: CGFloat = segment.unit.isEmpty ? 0
                : textWidth([segment.unit], font: unitFont, besideKern: m.besideKern,
                            extraKern: geometry.previewUnitExtraKern)
            let colW = max(digitsW, unitW)
            var digitCursor = cursorX + (colW - digitsW) / 2
            let kern = tracking(for: segment.digits, font: digitFont, besideKern: m.besideKern,
                                extraKern: digitExtraKern)
            let dimZero = flipAddedLeadingZero(padded: segment.digits, raw: segment.rawDigits)
            for (index, character) in segment.digits.enumerated() {
                if index > 0 { digitCursor += kern }
                let ink = index == 0 && dimZero ? dealZeroInk(colorMode: colorMode) : digitInk
                let glyph = NSAttributedString(string: String(character), attributes: [
                    .font: digitFont, .foregroundColor: ink,
                ])
                let glyphSize = glyph.size()
                glyph.draw(at: NSPoint(x: digitCursor, y: digitMidY - glyphSize.height / 2))
                digitCursor += ceil(glyphSize.width)
            }
            if !segment.unit.isEmpty {
                let unitKern = tracking(for: segment.unit, font: unitFont, besideKern: m.besideKern,
                                        extraKern: geometry.previewUnitExtraKern)
                // First letter in its own ink; the rest in the unit ink.
                let attributed = NSMutableAttributedString()
                for (index, character) in segment.unit.enumerated() {
                    attributed.append(NSAttributedString(string: String(character), attributes: [
                        .font: unitFont,
                        .foregroundColor: index == 0 ? unitFirstLetterInk : unitInk,
                        .kern: unitKern,
                    ]))
                }
                let size = attributed.size()
                // Units sit centred on the lower beside-reading row when
                // matching reading rows (digits already sit on the upper
                // row); otherwise they stack below the digits by the
                // value–unit gap.
                let unitBottomY = geometry.previewMatchReadingRows
                    ? midY + m.dualLineOffset + geometry.previewTextVerticalOffset - size.height / 2
                    : digitMidY + digitLineH / 2 + flipUnitGap(geometry: geometry)
                        + (unitLineH - size.height) / 2
                attributed.draw(at: NSPoint(
                    x: cursorX + (colW - (size.width - unitKern)) / 2,
                    y: unitBottomY
                ))
            }
            let isLast = segmentIndex == segments.count - 1
            let interSpace = motifPlainInterColumnSpace(geometry: geometry, digitFont: digitFont)
            if !isLast, geometry.previewMotifColon {
                // Two dots symmetric about the digit mid-height (like the
                // flip-card colon) rather than a ":" glyph, whose dots hug
                // the baseline and would sit in the digit's lower third.
                let colonCentreX = cursorX + colW + interSpace / 2
                let dotD = max(1.2, digitFont.capHeight * 0.15)
                let dotSpan = digitFont.capHeight * 0.38
                digitInk.setFill()
                for offset in [-dotSpan / 2, dotSpan / 2] {
                    NSBezierPath(ovalIn: NSRect(
                        x: colonCentreX - dotD / 2, y: digitMidY + offset - dotD / 2,
                        width: dotD, height: dotD
                    )).fill()
                }
            }
            cursorX += colW + (isLast ? 0 : interSpace)
        }
    }

    /// Sideways price tag (apex left/right): the upright tag turned 90°,
    /// values side by side on one line. The level fill drains from the
    /// base edge toward the apex. The darker back copy fans out behind
    /// the short main tag, rotated about the punched hole by the full
    /// back-tag angle (see `flipSidewaysBackAngleDegrees`).
    private static func drawSidewaysDealTag(
        rawLines: [String],
        paddedLines: [String],
        x: CGFloat,
        midY: CGFloat,
        geometry: DealTagGeometry,
        colorMode: IconColorMode,
        metrics m: Metrics
    ) {
        // Tag vertical offset: the whole tag (outline, hole, back copy)
        // shifts within the row. The text centre below stays anchored to
        // the row centre (`rowMidY`), so Tag vertical moves only the tag
        // and Text vertical only the text — matching the upright tag.
        let rowMidY = midY
        let midY = midY + geometry.previewTagVerticalOffset
        let apexLeft = geometry.previewFlipLayout == .apexLeft
        let w = dealVerticalTagBaseWidth(lines: paddedLines, geometry: geometry, metrics: m)
        let availableTagH = flipSidewaysMaxTagHeight(geometry: geometry, metrics: m)
        let cols = flipColumnMetrics(paddedLines: paddedLines, geometry: geometry, metrics: m,
                                     maxBlockH: availableTagH - 3)
        let tagH = flipSidewaysTagHeight(blockH: cols.blockH, geometry: geometry, metrics: m)
        let top = midY - tagH / 2
        let drop = verticalTagShoulderDrop(w: tagH, geometry: geometry)
        let outline = flipSidewaysOutline(x: x, midY: midY, w: w, tagH: tagH, geometry: geometry)
        func tagPath() -> NSBezierPath {
            let path = NSBezierPath()
            path.move(to: outline[0])
            for point in outline.dropFirst() { path.line(to: point) }
            path.close()
            return path
        }
        let mainInk = colorMode == .monochrome
            ? NSColor.white.withAlphaComponent(min(max(geometry.previewTagOpacity, 0), 1))
            : NSColor(
                srgbRed: min(max(geometry.tagColorRed, 0), 1),
                green: min(max(geometry.tagColorGreen, 0), 1),
                blue: min(max(geometry.tagColorBlue, 0), 1),
                alpha: min(max(geometry.previewTagOpacity, 0), 1)
            )
        let contourWidth = min(max(geometry.previewContourWidth, 0.25), 3)
        // Back copy: same outline rotated about the punched hole by the
        // full fan angle, shaded darker. Like the upright tag it is
        // clipped to outside the main tag's interior, so only the part
        // peeking beyond the main edges ever shows.
        let holePoint = flipSidewaysHolePoint(x: x, midY: midY, w: w, tagH: tagH, geometry: geometry)
        let backShade = min(max(geometry.backTagShade, 0), 1)
        let backBlended = mainInk.blended(withFraction: backShade, of: .black) ?? mainInk
        let backInk = NSColor(
            srgbRed: backBlended.redComponent,
            green: backBlended.greenComponent,
            blue: backBlended.blueComponent,
            alpha: mainInk.alphaComponent
        )
        let backPath: NSBezierPath? = {
            guard abs(geometry.backTagAngleDegrees) > 0.01 else { return nil }
            let rotated = verticalTagRotatedOutline(
                outline, pivot: holePoint,
                degrees: flipSidewaysBackAngleDegrees(geometry: geometry, w: w, tagH: tagH)
            )
            let path = NSBezierPath()
            path.move(to: rotated[0])
            for point in rotated.dropFirst() { path.line(to: point) }
            path.close()
            return path
        }()
        func clipOutsideMainTag() {
            let clip = NSBezierPath(rect: NSRect(x: x - w, y: top - w, width: w * 3, height: tagH + 2 * w))
            clip.append(tagPath())
            clip.windingRule = .evenOdd
            clip.addClip()
        }
        switch geometry.renderMode {
        case .solid:
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backInk.setFill()
                backPath.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            mainInk.setFill()
            tagPath().fill()
        case .contour:
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backPath.addClip()
                backInk.setStroke()
                backPath.lineWidth = contourWidth * 2
                backPath.stroke()
                NSGraphicsContext.restoreGraphicsState()
            }
            NSGraphicsContext.saveGraphicsState()
            tagPath().addClip()
            mainInk.setStroke()
            tagPath().lineWidth = contourWidth * 2
            tagPath().stroke()
            NSGraphicsContext.restoreGraphicsState()
        case .level, .singleLevel:
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backInk.setFill()
                backPath.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            let fraction = min(max(geometry.levelFraction, 0), 1)
            NSGraphicsContext.saveGraphicsState()
            tagPath().addClip()
            mainInk.setFill()
            let fillX = apexLeft ? x + w * (1 - fraction) : x
            NSBezierPath(rect: NSRect(x: fillX, y: top, width: w * fraction, height: tagH)).fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState()
            tagPath().addClip()
            mainInk.setStroke()
            tagPath().lineWidth = contourWidth * 2
            tagPath().stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        // Punched hole near the apex, punched through like the upright tag —
        // last, so it clears the back copy too (both share the pivot).
        let holeR = min(CGFloat(1.7), drop * 0.34) * geometry.holeScale
        if let cg = NSGraphicsContext.current?.cgContext {
            cg.saveGState()
            cg.setBlendMode(.destinationOut)
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: holePoint.x - holeR, y: holePoint.y - holeR, width: holeR * 2, height: holeR * 2)).fill()
            cg.restoreGState()
        }
        let inks = flipPreviewInks(geometry: geometry, mainInk: mainInk)
        let valueScale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
        let centreY = rowMidY - (geometry.previewMatchReadingRows ? 0 : geometry.extraTextRaise) + geometry.previewTextVerticalOffset
        let segments = flipColumnSegments(paddedLines: paddedLines, rawLines: rawLines, geometry: geometry)
        let contentWidth = flipSidewaysContentWidth(lines: paddedLines, geometry: geometry, metrics: m)
        // Centre the columns in the usable span: apex reserve (full
        // shoulder drop) on the apex side, side padding on the base side.
        let apexReserve = flipSidewaysApexReserve(blockH: cols.blockH, geometry: geometry, metrics: m)
        let usableX = (apexLeft ? x + apexReserve : x + geometry.sidePadding) + geometry.previewContentHorizontalOffset
        let usableW = w - apexReserve - geometry.sidePadding
        var cursor = usableX + max(0, (usableW - contentWidth) / 2)
        let blockTopY = centreY - cols.blockH / 2
        for (index, segment) in segments.enumerated() {
            let effW = cols.columnWidths[index] * valueScale
            let centreX = cursor + effW / 2
            withHorizontalScale(valueScale, centreX: centreX) {
                drawFlipColumn(segment: segment, centreX: centreX, topY: blockTopY, cols: cols,
                               inks: inks, besideKern: m.besideKern, geometry: geometry)
            }
            cursor += effW
            if index < segments.count - 1 { cursor += flipSegmentGap(geometry: geometry) }
        }
    }

    /// Runs `body` with the x axis scaled about `centreX` (preview text
    /// squeeze: <1 narrows glyphs and the gaps between them alike, centred
    /// on the tag centre so lines stay put). No-op at scale 1.
    private static func withHorizontalScale(_ scale: CGFloat, centreX: CGFloat, _ body: () -> Void) {
        guard abs(scale - 1) > 0.001, let cg = NSGraphicsContext.current?.cgContext else {
            body()
            return
        }
        cg.saveGState()
        cg.translateBy(x: centreX, y: 0)
        cg.scaleBy(x: scale, y: 1)
        cg.translateBy(x: -centreX, y: 0)
        body()
        cg.restoreGState()
    }

    /// Width of the main vertical tag for `lines`: longest line at the tag font
    /// plus `sidePadding` per side, floored at `minWidth`.
    private static func dealVerticalTagBaseWidth(lines rawLines: [String], geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        // Zero padding changes the drawn text, so every measurement below
        // (and the width reserved by the caller) sees the padded lines.
        let lines = flipPaddedLines(rawLines, geometry: geometry)
        let font = NSFont.monospacedSystemFont(ofSize: geometry.fontSize, weight: .light)
        let singleUnit = lines.count == 2 && Int(lines[0]) != nil && ["d", "h", "m"].contains(lines[1])
        if geometry.previewFlipLayout == .apexLeft || geometry.previewFlipLayout == .apexRight {
            let content = flipSidewaysContentWidth(lines: lines, geometry: geometry, metrics: m)
            let cols = flipColumnMetrics(paddedLines: lines, geometry: geometry, metrics: m,
                                         maxBlockH: flipSidewaysMaxTagHeight(geometry: geometry, metrics: m) - 3)
            let apexReserve = flipSidewaysApexReserve(blockH: cols.blockH, geometry: geometry, metrics: m)
            return max(4, max(geometry.minWidth, content + apexReserve + geometry.sidePadding) + geometry.previewWidthAdjustment)
        }
        if geometry.previewFlipLayout == .motifLeft {
            if geometry.previewMotifPlainValues {
                // Plain quota-style columns side by side (see
                // `drawMotifPlainColumns`): sum of column widths + gaps.
                // Stacked rows instead reserve the widest row (digits +
                // single unit letter at the digit font, kern between).
                let segments = flipColumnSegments(paddedLines: lines, rawLines: lines, geometry: geometry)
                let digitFont = motifPlainDigitFont(geometry: geometry, metrics: m)
                let digitExtraKern = motifPlainDigitExtraKern(geometry: geometry)
                if geometry.previewMotifStackedRows, segments.count > 1 {
                    let kern = tracking(for: "00", font: digitFont, besideKern: m.besideKern, extraKern: digitExtraKern)
                    let widestRow = segments.map { segment -> CGFloat in
                        let digitsW = plainMotifDigitsWidth(
                            text: segment.digits, font: digitFont,
                            besideKern: m.besideKern, extraKern: digitExtraKern
                        )
                        guard let letter = segment.unit.first else { return digitsW }
                        let letterW = ceil(NSAttributedString(
                            string: String(letter), attributes: [.font: digitFont]
                        ).size().width)
                        return digitsW + (segment.digits.isEmpty ? 0 : kern + digitUnitGap) + letterW
                    }.max() ?? 0
                    return max(4, flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry)
                               + widestRow + geometry.previewWidthAdjustment)
                }
                let unitFont = motifUnitFont(geometry: geometry)
                let columnWidths = segments.map { segment -> CGFloat in
                    let digitsW = plainMotifDigitsWidth(
                        text: segment.digits, font: digitFont,
                        besideKern: m.besideKern, extraKern: digitExtraKern
                    )
                    let unitW: CGFloat = segment.unit.isEmpty ? 0
                        : textWidth([segment.unit], font: unitFont, besideKern: m.besideKern,
                                    extraKern: geometry.previewUnitExtraKern)
                    return max(digitsW, unitW)
                }
                let interSpace = motifPlainInterColumnSpace(geometry: geometry, digitFont: digitFont)
                let textTotal = columnWidths.reduce(0, +)
                    + interSpace * CGFloat(max(0, columnWidths.count - 1))
                return max(4, flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry)
                           + textTotal + geometry.previewWidthAdjustment)
            }
            var upright = geometry
            upright.previewFlipLayout = .upright
            let uprightTextWidth = dealVerticalTagBaseWidth(lines: lines, geometry: upright, metrics: m)
            return flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry) + uprightTextWidth
        }
        if geometry.previewFlipCards {
            // Columns stacked in the upright tag: width = widest column.
            let segmentCount = flipColumnSegments(paddedLines: lines, rawLines: lines, geometry: geometry).count
            let availablePerColumn = (m.height - geometry.lift - max(0, geometry.bottomInset) - 4
                - CGFloat(max(0, segmentCount - 1)) * 2) / CGFloat(max(1, segmentCount))
            let cols = flipColumnMetrics(paddedLines: lines, geometry: geometry, metrics: m, maxBlockH: availablePerColumn)
            let widest = cols.columnWidths.max() ?? 0
            let scale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
            return max(4, max(geometry.minWidth, widest * scale + 2 * geometry.sidePadding) + geometry.previewWidthAdjustment)
        }
        #if DEBUG
        let valueScale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
        let unitScale = min(max(geometry.previewUnitHorizontalScale, 0.3), 1.3)
        let valueKern = geometry.previewValueExtraKern
        let unitKern = geometry.previewUnitExtraKern
        let widthAdjustment = geometry.previewWidthAdjustment
        #else
        let valueScale: CGFloat = 1
        let unitScale: CGFloat = 1
        let valueKern: CGFloat = 0
        let unitKern: CGFloat = 0
        let widthAdjustment: CGFloat = 0
        #endif
        #if DEBUG
        if geometry.previewSingleUnit, lines.count >= 2 {
            let unitIdx = geometry.previewUnitFirst ? 0 : 1
            let unitText = lines[unitIdx]
            let unit = NSMutableAttributedString()
            for (index, character) in unitText.enumerated() {
                let size = index == 0 ? geometry.previewUnitFirstFontSize : geometry.previewUnitFontSize
                let unitFont = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .light)
                unit.append(NSAttributedString(string: String(character), attributes: [
                    .font: unitFont,
                    .kern: tracking(for: unitText, font: unitFont, besideKern: m.besideKern, extraKern: unitKern),
                ]))
            }
            let numberWidth: CGFloat = geometry.previewFlipCards
                ? measuredFlipTagLineWidth(
                    text: lines[1 - unitIdx],
                    digitFont: flipDigitFont(size: geometry.fontSize, geometry: geometry),
                    unitFont: tagUnitLetterFont(lineIndex: 1 - unitIdx, geometry: geometry),
                    besideKern: m.besideKern,
                    extraKern: valueKern
                )
                : textWidth([lines[1 - unitIdx]], font: font, besideKern: m.besideKern, extraKern: valueKern)
            let squeezed = max(numberWidth * valueScale, ceil(unit.size().width) * unitScale)
            return max(4, max(geometry.minWidth, squeezed + 2 * geometry.sidePadding) + geometry.previewWidthAdjustment)
        }
        #endif
        if singleUnit {
            let unitFont = NSFont.monospacedSystemFont(ofSize: 8, weight: .light)
            let width = max(textWidth([lines[0]], font: font, besideKern: m.besideKern, extraKern: valueKern) * valueScale,
                            textWidth([lines[1]], font: unitFont, besideKern: m.besideKern, extraKern: unitKern) * unitScale)
            return max(4, max(geometry.minWidth, width + 2 * geometry.sidePadding) + widthAdjustment)
        }
        // Two-line stack: measure each line at its drawn sizes (line 2 and
        // unit letters may be smaller than the number size), so the tag
        // hugs the ink and side padding is the true inset.
        let text = lines.indices.map { index -> CGFloat in
            let digitFont = tagLineDigitFont(lineIndex: index, geometry: geometry)
            #if DEBUG
            if geometry.previewFlipCards {
                return measuredFlipTagLineWidth(
                    text: lines[index],
                    digitFont: flipDigitFont(size: digitFont.pointSize, geometry: geometry),
                    unitFont: tagUnitLetterFont(lineIndex: index, geometry: geometry),
                    besideKern: m.besideKern,
                    extraKern: valueKern
                )
            }
            #endif
            return measuredTagLineWidth(
                text: lines[index],
                digitFont: digitFont,
                unitFont: tagUnitLetterFont(lineIndex: index, geometry: geometry),
                besideKern: m.besideKern,
                extraKern: valueKern
            )
        }.max() ?? 0
        return max(4, max(geometry.minWidth, text * valueScale + 2 * geometry.sidePadding) + widthAdjustment)
    }

    /// Column width reserved for the vertical tag: the main tag plus however
    /// far the rotated back tag peeks past its ends, so the fan neither
    /// collides with the next dial nor clips at the image edge. Computed in
    /// tag-local coords (`x = 0`, `midY = 0`); the drawing reuses the same
    /// outline helpers at the real origin.
    private static func dealVerticalTagWidth(lines: [String], geometry: DealTagGeometry, metrics m: Metrics) -> CGFloat {
        let w = dealVerticalTagBaseWidth(lines: lines, geometry: geometry, metrics: m)
        // Motif layout draws no enclosing tag/body, so no fan to reserve.
        if geometry.previewFlipLayout == .motifLeft { return w }
        if geometry.previewFlipLayout == .apexLeft || geometry.previewFlipLayout == .apexRight {
            // Sideways: reserve however far the full-angle back copy
            // peeks past either end of the main tag (tag-local coords).
            guard abs(geometry.backTagAngleDegrees) > 0.01 else { return w }
            let paddedLines = flipPaddedLines(lines, geometry: geometry)
            let cols = flipColumnMetrics(paddedLines: paddedLines, geometry: geometry, metrics: m,
                                         maxBlockH: flipSidewaysMaxTagHeight(geometry: geometry, metrics: m) - 3)
            let tagH = flipSidewaysTagHeight(blockH: cols.blockH, geometry: geometry, metrics: m)
            let rotated = verticalTagRotatedOutline(
                flipSidewaysOutline(x: 0, midY: 0, w: w, tagH: tagH, geometry: geometry),
                pivot: flipSidewaysHolePoint(x: 0, midY: 0, w: w, tagH: tagH, geometry: geometry),
                degrees: flipSidewaysBackAngleDegrees(geometry: geometry, w: w, tagH: tagH)
            )
            let minX = rotated.map(\.x).min() ?? 0
            let maxX = rotated.map(\.x).max() ?? w
            return w + max(0, maxX - w) + max(0, -minX)
        }
        guard abs(geometry.backTagAngleDegrees) > 0.01 else { return w }
        let top = -m.height / 2 - geometry.lift
        let bottom = m.height / 2 - max(0, geometry.bottomInset)
        let outline = verticalTagOutline(x: 0, w: w, top: top, bottom: bottom, shoulderDrop: verticalTagShoulderDrop(w: w, geometry: geometry), cornerRadius: geometry.cornerRadius)
        let rotated = verticalTagRotatedOutline(outline, pivot: verticalTagHoleCenter(x: 0, w: w, top: top, shoulderDrop: verticalTagShoulderDrop(w: w, geometry: geometry)), degrees: geometry.backTagAngleDegrees)
        let rightPeek = max(0, (rotated.map(\.x).max() ?? w) - w)
        return w + rightPeek
    }

    private static func verticalTagShoulderDrop(w: CGFloat, geometry: DealTagGeometry) -> CGFloat {
        let halfAngle = Double(geometry.apexDegrees) / 2 * .pi / 180
        return CGFloat(Double(w / 2) / Foundation.tan(halfAngle))
    }

    private static func verticalTagHoleCenter(x: CGFloat, w: CGFloat, top: CGFloat, shoulderDrop: CGFloat) -> NSPoint {
        NSPoint(x: x + w / 2, y: top + shoulderDrop * 0.6)
    }

    private static func verticalTagOutline(x: CGFloat, w: CGFloat, top: CGFloat, bottom: CGFloat, shoulderDrop: CGFloat, cornerRadius: CGFloat) -> [NSPoint] {
        let cx = x + w / 2
        let corners = [
            NSPoint(x: cx, y: top),
            NSPoint(x: x + w, y: top + shoulderDrop),
            NSPoint(x: x + w, y: bottom),
            NSPoint(x: x, y: bottom),
            NSPoint(x: x, y: top + shoulderDrop),
        ]
        return roundedPolygonOutline(corners, cornerRadius: cornerRadius)
    }

    /// Corner rounding for any tag polygon (corner 0 is the apex and takes
    /// a true radius; the rest take `cornerRadius` as tangent length).
    private static func roundedPolygonOutline(_ corners: [NSPoint], cornerRadius: CGFloat) -> [NSPoint] {
        guard cornerRadius > 0.01 else { return corners }

        // Round every corner, apex included: swap each sharp corner for
        // samples along the fillet arc tangent to both adjacent edges, so
        // the outline stays a plain point list the back-tag rotation reuses.
        // Bottom corners take a true radius of `cornerRadius`; the obtuse
        // shoulders take the same tangent length instead, so they read as
        // round as the bottom (a true 3pt radius there only travels ≈1.6pt
        // along the edges and looks near-sharp); the apex takes a true
        // radius, blunting the point. Tangent length is halved at most per
        // edge so arcs never overlap on short edges (narrow tags).
        var outline: [NSPoint] = []
        for index in 0..<corners.count {
            let corner = corners[index]
            let prev = corners[(index - 1 + corners.count) % corners.count]
            let next = corners[(index + 1) % corners.count]
            let toPrev = CGVector(dx: prev.x - corner.x, dy: prev.y - corner.y)
            let toNext = CGVector(dx: next.x - corner.x, dy: next.y - corner.y)
            let prevLen = CGFloat(hypot(Double(toPrev.dx), Double(toPrev.dy)))
            let nextLen = CGFloat(hypot(Double(toNext.dx), Double(toNext.dy)))
            guard prevLen > 0, nextLen > 0 else {
                outline.append(corner)
                continue
            }
            let u = CGVector(dx: toPrev.dx / prevLen, dy: toPrev.dy / prevLen)
            let v = CGVector(dx: toNext.dx / nextLen, dy: toNext.dy / nextLen)
            let cosTheta = max(-1, min(1, Double(u.dx * v.dx + u.dy * v.dy)))
            let theta = Foundation.acos(cosTheta)
            let tanHalf = Foundation.tan(theta / 2)
            guard tanHalf > 0.001 else {
                outline.append(corner)
                continue
            }
            let tangentTarget = index == 0 ? Double(cornerRadius) / tanHalf : Double(cornerRadius)
            let tangent = min(tangentTarget, Double(prevLen) / 2, Double(nextLen) / 2)
            guard tangent > 0.01 else {
                outline.append(corner)
                continue
            }
            let radius = CGFloat(tangent * tanHalf)
            let bisectorLen = CGFloat(hypot(Double(u.dx + v.dx), Double(u.dy + v.dy)))
            guard bisectorLen > 0.001 else {
                outline.append(corner)
                continue
            }
            let centreDistance = radius / CGFloat(Foundation.sin(theta / 2))
            let centre = NSPoint(
                x: corner.x + (u.dx + v.dx) / bisectorLen * centreDistance,
                y: corner.y + (u.dy + v.dy) / bisectorLen * centreDistance
            )
            let start = Foundation.atan2(Double(corner.y + u.dy * CGFloat(tangent) - centre.y), Double(corner.x + u.dx * CGFloat(tangent) - centre.x))
            var delta = Foundation.atan2(Double(corner.y + v.dy * CGFloat(tangent) - centre.y), Double(corner.x + v.dx * CGFloat(tangent) - centre.x)) - start
            if delta > Double.pi { delta -= 2 * Double.pi }
            if delta < -Double.pi { delta += 2 * Double.pi }
            let steps = max(2, Int(ceil(abs(delta) / (Double.pi / 12))))
            for step in 0...steps {
                let angle = start + delta * Double(step) / Double(steps)
                outline.append(NSPoint(
                    x: centre.x + radius * CGFloat(Foundation.cos(angle)),
                    y: centre.y + radius * CGFloat(Foundation.sin(angle))
                ))
            }
        }
        return outline
    }

    /// Screen-clockwise for positive angles (flipped coords, y down); the
    /// shipped negative angle fans the copy out on the right.
    private static func verticalTagRotatedOutline(_ points: [NSPoint], pivot: NSPoint, degrees: CGFloat) -> [NSPoint] {
        let radians = Double(degrees) * .pi / 180
        let cosA = CGFloat(Foundation.cos(radians))
        let sinA = CGFloat(Foundation.sin(radians))
        return points.map { point -> NSPoint in
            let dx = point.x - pivot.x
            let dy = point.y - pivot.y
            return NSPoint(x: pivot.x + dx * cosA - dy * sinA,
                           y: pivot.y + dx * sinA + dy * cosA)
        }
    }

    /// Deal-green vertical tag behind white timeout text. `x` is the tag's
    /// left edge; the column width was reserved by the caller
    /// (`dealVerticalTagWidth`).
    private static func drawDealTag(
        lines: [(text: String, faded: Bool)],
        style: DealBesideStyle,
        geometry: DealTagGeometry,
        x: CGFloat,
        midY: CGFloat,
        colorMode: IconColorMode,
        metrics m: Metrics
    ) {
        // The caller only routes tag styles here (see `showsTag`).
        guard style.showsTag else { return }

        // .verticalTag: pointed top + shouldered body with rounded corners, width hugging the longest line
        // (see `dealVerticalTagBaseWidth`; `dealVerticalTagWidth` reserves the back
        // tag's rightward peek on top). Apex lifted 0.5pt (just crops at the image top);
        // the bottom stops `geometry.bottomInset` short of the row bottom. A darker
        // copy behind the main tag fans out by `geometry.backTagAngleDegrees` about
        // the punched hole (the tag's hanging point) — negative (anticlockwise)
        // peeks out on the right, like a stacked pair of price tags.
        let rawLineTexts = lines.map(\.text)
        let paddedTexts = flipPaddedLines(rawLineTexts, geometry: geometry)
        let lines = zip(lines, paddedTexts).map { (text: $1, faded: $0.faded) }
        if geometry.previewFlipLayout == .apexLeft || geometry.previewFlipLayout == .apexRight {
            drawSidewaysDealTag(
                rawLines: rawLineTexts,
                paddedLines: lines.map(\.text),
                x: x, midY: midY, geometry: geometry, colorMode: colorMode, metrics: m
            )
            return
        }
        let w = dealVerticalTagBaseWidth(lines: lines.map(\.text), geometry: geometry, metrics: m)
        // Shipped geometry bakes −0.5 (visually up; flipped coordinates).
        let tagVerticalOffset = geometry.previewTagVerticalOffset
        let top = midY + tagVerticalOffset - m.height / 2 - geometry.lift
        let bottom = midY + tagVerticalOffset + m.height / 2 - max(0, geometry.bottomInset)
        let cx = x + w / 2
        // Shoulder drop from the apex, scaled to hold the apex angle (a fixed drop
        // makes narrow tags sharp; 115° at min width drops only ≈4.5pt).
        let shoulderDrop = verticalTagShoulderDrop(w: w, geometry: geometry)
        let holeR = min(CGFloat(1.7), shoulderDrop * 0.34) * geometry.holeScale
        let holeCY = top + shoulderDrop * 0.6
        let points = verticalTagOutline(x: x, w: w, top: top, bottom: bottom, shoulderDrop: shoulderDrop, cornerRadius: geometry.cornerRadius)
        func tagPath(_ outline: [NSPoint]) -> NSBezierPath {
            let path = NSBezierPath()
            path.move(to: outline[0])
            for point in outline.dropFirst() { path.line(to: point) }
            path.close()
            return path
        }
        // Monochrome: white tag (letters still punched through), never deal green.
        let mainInk = colorMode == .monochrome
            ? NSColor.white
            : NSColor(
                srgbRed: min(max(geometry.tagColorRed, 0), 1),
                green: min(max(geometry.tagColorGreen, 0), 1),
                blue: min(max(geometry.tagColorBlue, 0), 1),
                alpha: 1
            )
        let backShade = min(max(geometry.backTagShade, 0), 1)
        let backInk = mainInk.blended(withFraction: backShade, of: .black) ?? mainInk
        #if DEBUG
        let tagAlpha = min(max(geometry.previewTagOpacity, 0), 1)
        let tagPaintInk = mainInk.withAlphaComponent(tagAlpha)
        let backPaintInk = backInk.withAlphaComponent(tagAlpha)
        #else
        let tagPaintInk = mainInk
        let backPaintInk = backInk
        #endif
        let backPath: NSBezierPath? = abs(geometry.backTagAngleDegrees) > 0.01
            ? tagPath(verticalTagRotatedOutline(points, pivot: verticalTagHoleCenter(x: x, w: w, top: top, shoulderDrop: shoulderDrop), degrees: geometry.backTagAngleDegrees))
            : nil
        // Clip to everything except the main tag's interior, so the rotated
        // back copy is only ever seen peeking beyond the main tag's edges —
        // never through a hollow (contour), partly drained (level) or
        // translucent main tag.
        func clipOutsideMainTag() {
            let clip = NSBezierPath(rect: NSRect(x: x - w, y: top - w, width: w * 3, height: (bottom - top) + 2 * w))
            clip.append(tagPath(points))
            clip.windingRule = .evenOdd
            clip.addClip()
        }
        let contourWidth = min(max(geometry.previewContourWidth, 0.25), 3)
        let isMotifLayout = geometry.previewFlipLayout == .motifLeft
        if isMotifLayout {
            // Motif layout: a small price tag on the left with a darker
            // copy fanned out behind it, like a stacked pair of hanging
            // tags — both copies rotate about one shared pivot at the
            // centre of the pair, close to the apex (the punched hole):
            // the back copy takes the back-tag angle and the motif
            // itself tilts the opposite way by the same amount, so the
            // pair fans apart symmetrically from the hanging point.
            // The values render as plain text on its right, in the
            // column the flipped text alignment below reserves. No
            // enclosing body.
            let motifW = motifTagWidth(geometry: geometry)
            let motifH = motifTagHeight(geometry: geometry)
            let motifBounds = flipMotifBounds(geometry: geometry)
            let motifCentre = NSPoint(
                x: x + motifBounds.width / 2 + motifBounds.centreOffsetX,
                y: midY + tagVerticalOffset
            )
            let motifDrop = verticalTagShoulderDrop(w: motifW, geometry: geometry)
            let motifTop = motifCentre.y - motifH / 2
            let motifPivot = NSPoint(x: motifCentre.x, y: motifTop + motifDrop * 0.6)
            let motifBaseOutline = verticalTagOutline(
                x: motifCentre.x - motifW / 2, w: motifW,
                top: motifTop, bottom: motifCentre.y + motifH / 2,
                shoulderDrop: motifDrop, cornerRadius: geometry.cornerRadius
            )
            func tagPath(forOutline outline: [NSPoint]) -> NSBezierPath {
                let path = NSBezierPath()
                path.move(to: outline[0])
                for point in outline.dropFirst() { path.line(to: point) }
                path.close()
                return path
            }
            // Front copy tilts opposite the back copy; the overall
            // rotation turns the whole pair (and the print below) about
            // the shared pivot without changing the fan between them.
            let motifFrontDegrees = geometry.previewMotifOverallRotation - geometry.backTagAngleDegrees
            let motifPath = tagPath(forOutline: verticalTagRotatedOutline(
                motifBaseOutline, pivot: motifPivot,
                degrees: motifFrontDegrees
            ))
            let motifBackPath = tagPath(forOutline: verticalTagRotatedOutline(
                motifBaseOutline, pivot: motifPivot,
                degrees: geometry.previewMotifOverallRotation + geometry.backTagAngleDegrees
            ))
            // Back copy first, clipped to outside the motif so it only
            // ever peeks beyond the motif's edges (same rule as upright).
            if abs(geometry.backTagAngleDegrees) > 0.01 {
                let clip = NSBezierPath(rect: NSRect(
                    x: motifCentre.x - motifW * 2, y: motifTop - motifW,
                    width: motifW * 4, height: motifH + motifW * 2
                ))
                clip.append(motifPath)
                clip.windingRule = .evenOdd
                switch geometry.renderMode {
                case .solid, .level, .singleLevel:
                    NSGraphicsContext.saveGraphicsState()
                    clip.addClip()
                    backPaintInk.setFill()
                    motifBackPath.fill()
                    NSGraphicsContext.restoreGraphicsState()
                case .contour:
                    NSGraphicsContext.saveGraphicsState()
                    clip.addClip()
                    motifBackPath.addClip()
                    backPaintInk.setStroke()
                    motifBackPath.lineWidth = contourWidth * 2
                    motifBackPath.stroke()
                    NSGraphicsContext.restoreGraphicsState()
                }
            }
            switch geometry.renderMode {
            case .solid, .level, .singleLevel:
                tagPaintInk.setFill()
                motifPath.fill()
            case .contour:
                tagPaintInk.setStroke()
                motifPath.lineWidth = contourWidth
                motifPath.stroke()
            }
            let motifHoleR = min(CGFloat(1.7), motifDrop * 0.34) * geometry.holeScale
            // The hole is the fan pivot itself, so it stays put.
            let motifHole = motifPivot
            if let cg = NSGraphicsContext.current?.cgContext {
                cg.saveGState()
                cg.setBlendMode(.destinationOut)
                NSColor.black.setFill()
                NSBezierPath(ovalIn: NSRect(
                    x: motifHole.x - motifHoleR, y: motifHole.y - motifHoleR,
                    width: motifHoleR * 2, height: motifHoleR * 2
                )).fill()
                cg.restoreGState()
            }
            // Printed tag text (preview trial): runs vertically along the
            // tag body (reading bottom-to-top), rotated with the motif's
            // own tilt about the shared pivot. It keeps its chosen size
            // regardless of tag width — centred across the body with no
            // side padding — and only shrinks to fit the body's length
            // below the shoulder. Clipped to the motif outline.
            let tagPrint = geometry.previewMotifTagText.trimmingCharacters(in: .whitespaces)
            if !tagPrint.isEmpty {
                // The glyphs punch through the tag so the real menu bar shows through.
                let printInk = NSColor.black
                let bodyTop = motifTop + motifDrop + 0.5
                let bodyBottom = motifTop + motifH - 0.5
                let availLen = max(4, bodyBottom - bodyTop)
                var printSize = min(max(geometry.previewMotifTagTextSize, 3), 14)
                func printAttributed(_ size: CGFloat) -> NSAttributedString {
                    NSAttributedString(string: tagPrint, attributes: [
                        .font: NSFont.systemFont(ofSize: size, weight: .semibold),
                        .foregroundColor: printInk,
                        .kern: geometry.previewMotifTagTextKern,
                    ])
                }
                var printed = printAttributed(printSize)
                // Only the along-tag length constrains the print size:
                // narrowing the tag does not shrink the text. The print
                // stays centred across the full tag width with no side
                // padding (clipped to the outline if it ever overflows).
                while printSize > 3, printed.size().width > availLen {
                    printSize -= 0.5
                    printed = printAttributed(printSize)
                }
                let printedSize = printed.size()
                let printCentre = verticalTagRotatedOutline(
                    [NSPoint(x: motifCentre.x, y: (bodyTop + bodyBottom) / 2)],
                    pivot: motifPivot, degrees: motifFrontDegrees
                )[0]
                // −90°: the print reads bottom→up (first letter lowest),
                // carried along by the motif's overall rotation.
                let totalDegrees = motifFrontDegrees - 90
                NSGraphicsContext.saveGraphicsState()
                motifPath.addClip()
                if let cg = NSGraphicsContext.current?.cgContext {
                    cg.setBlendMode(.destinationOut)
                    cg.translateBy(x: printCentre.x, y: printCentre.y)
                    cg.rotate(by: CGFloat(Double(totalDegrees) * .pi / 180))
                    printed.draw(at: NSPoint(x: -printedSize.width / 2, y: -printedSize.height / 2))
                }
                NSGraphicsContext.restoreGraphicsState()
            }
            if geometry.previewMotifPlainValues {
                // Tag-only mode stops after the tag (and its print).
                if style != .tagOnly {
                    drawMotifPlainColumns(
                        rawLines: rawLineTexts,
                        paddedLines: lines.map(\.text),
                        x: x, midY: midY, geometry: geometry, colorMode: colorMode, metrics: m, mainInk: mainInk
                    )
                }
                return
            }
        } else {
        switch geometry.renderMode {
        case .solid:
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backPaintInk.setFill()
                backPath.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            tagPaintInk.setFill()
            tagPath(points).fill()
        case .contour:
            // Strokes are clipped to their path's interior (at 2× width, so
            // the visible inner half keeps the chosen thickness): the outer
            // edge stays on the outline, so contour never makes the shape
            // bigger than solid.
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backPath.addClip()
                backPaintInk.setStroke()
                backPath.lineWidth = contourWidth * 2
                backPath.stroke()
                NSGraphicsContext.restoreGraphicsState()
            }
            let mainPath = tagPath(points)
            NSGraphicsContext.saveGraphicsState()
            mainPath.addClip()
            tagPaintInk.setStroke()
            mainPath.lineWidth = contourWidth * 2
            mainPath.stroke()
            NSGraphicsContext.restoreGraphicsState()
        case .level, .singleLevel:
            // Tank-gauge look: full outline stroked, fill only below the
            // level line (fraction remaining drains downward over time).
            if let backPath {
                NSGraphicsContext.saveGraphicsState()
                clipOutsideMainTag()
                backPaintInk.setFill()
                backPath.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            let fraction = min(max(geometry.levelFraction, 0), 1)
            let levelY = bottom - (bottom - top) * fraction
            NSGraphicsContext.saveGraphicsState()
            tagPath(points).addClip()
            tagPaintInk.setFill()
            NSBezierPath(rect: NSRect(x: x, y: levelY, width: w, height: bottom - levelY)).fill()
            NSGraphicsContext.restoreGraphicsState()
            let mainPath = tagPath(points)
            NSGraphicsContext.saveGraphicsState()
            mainPath.addClip()
            mainPath.lineWidth = contourWidth * 2
            tagPaintInk.setStroke()
            mainPath.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        // Punched hole near the point (transparent, like the wait-motif coffee punch),
        // centred in the point and shrunk to fit shallow points. Punched last so it
        // clears the back tag too — both holes share the pivot.
        if let cg = NSGraphicsContext.current?.cgContext {
            cg.saveGState()
            cg.setBlendMode(.destinationOut)
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: cx - holeR, y: holeCY - holeR, width: holeR * 2, height: holeR * 2)).fill()
            cg.restoreGState()
        }
        }
        // Text at the canonical beside centres — the ±4.5pt dual-stack lines, or
        // the row centre for one line — offset only by the preview's
        // `extraTextRaise` (0 in the shipped look). Light on both lines,
        // matching the beside-ring text (digits and unit letters light);
        // white in the shipped look (preview may recolour / fade / squeeze).
        let tagFont = NSFont.monospacedSystemFont(ofSize: geometry.fontSize, weight: .light)
        let singleUnit = lines.count == 2 && Int(lines[0].text) != nil
            && ["d", "h", "m"].contains(lines[1].text)
        #if DEBUG
        // Match quota/elapsed rows: centres snap to the beside readings'
        // ±dualLineOffset, ignoring line spacing and text raise.
        let matchReadingRows = geometry.previewMatchReadingRows
        let lineOffset = matchReadingRows ? m.dualLineOffset
            : (singleUnit && !geometry.previewSingleUnit ? 3.5 : geometry.previewLineSpacing / 2)
        #else
        let matchReadingRows = false
        let lineOffset = singleUnit ? 3.5 : m.dualLineOffset
        #endif
        let textRaise = matchReadingRows ? 0 : geometry.extraTextRaise
        #if DEBUG
        let textVerticalOffset = geometry.previewTextVerticalOffset
        #else
        let textVerticalOffset: CGFloat = 0
        #endif
        let centers: [CGFloat] = lines.count >= 2
            ? [midY - lineOffset - textRaise + textVerticalOffset,
               midY + lineOffset - textRaise + textVerticalOffset]
            : [midY - textRaise + textVerticalOffset]
        #if DEBUG
        let valueScale = min(max(geometry.previewValueHorizontalScale, 0.3), 1.3)
        let unitScale = min(max(geometry.previewUnitHorizontalScale, 0.3), 1.3)
        let valueExtraKern = geometry.previewValueExtraKern
        let unitExtraKern = geometry.previewUnitExtraKern
        let textOpacity = min(max(geometry.previewTextOpacity, 0), 1)
        let customTextInk = NSColor(
            srgbRed: min(max(geometry.previewTextColorRed, 0), 1),
            green: min(max(geometry.previewTextColorGreen, 0), 1),
            blue: min(max(geometry.previewTextColorBlue, 0), 1),
            alpha: textOpacity
        )
        // Contour mode may still ask for tag-coloured text; that wins over
        // the picked colour, but the text opacity applies either way.
        let textInk = colorMode == .monochrome ? NSColor.white
            : (geometry.renderMode == .contour && geometry.contourTextUsesTagColor
                ? mainInk.withAlphaComponent(textOpacity) : customTextInk)
        // Unit ink is picked independently (unit letters / unit line); the
        // contour tag-colour override wins over it too, at the text opacity.
        let unitTextInk = alphaScaled(dealUnitInk(colorMode: colorMode), geometry.previewUnitTextOpacity)
        let flipInks = flipPreviewInks(geometry: geometry, mainInk: mainInk)
        let zeroTextInk = dealZeroInk(colorMode: colorMode)
        let flipperBoxInk = flipInks.box
        #else
        let valueScale: CGFloat = 1
        let unitScale: CGFloat = 1
        let valueExtraKern: CGFloat = 0
        let unitExtraKern: CGFloat = 0
        let textInk = NSColor.white
        let unitTextInk = dealUnitInk(colorMode: colorMode)
        #endif
        // Text column: the full tag width upright, or the space right of
        // the motif in the motif layout.
        #if DEBUG
        let textOriginX = isMotifLayout ? x + flipMotifReservedWidth(geometry: geometry) + flipMotifGap(geometry: geometry) : x
        let textAreaWidth = isMotifLayout ? w - flipMotifReservedWidth(geometry: geometry) - flipMotifGap(geometry: geometry) : w
        #else
        let textOriginX = x
        let textAreaWidth = w
        #endif
        // Unscaled draw x for a line of `naturalWidth` under the preview
        // alignment + squeeze: the line is placed by its *squeezed* width
        // (left/right keep the tag's side padding as the inset), then offset
        // back by half the squeeze difference, since the squeeze pivots on
        // the line's own centre. Centre/right placement uses the effective
        // width excluding the trailing kern measured after the last glyph
        // (negative kern would otherwise shift the ink right of centre).
        // Centre alignment = shipped look.
        func alignedDrawX(_ naturalWidth: CGFloat, trailingKern: CGFloat, scale: CGFloat) -> CGFloat {
            let visualWidth = (naturalWidth - trailingKern) * scale
            let visualX: CGFloat
            #if DEBUG
            switch geometry.previewTextAlignment {
            case .left: visualX = textOriginX + geometry.sidePadding
            case .centre: visualX = textOriginX + (textAreaWidth - visualWidth) / 2
            case .right: visualX = textOriginX + textAreaWidth - visualWidth - geometry.sidePadding
            }
            #else
            visualX = textOriginX + (textAreaWidth - visualWidth) / 2
            #endif
            return visualX - naturalWidth * (1 - scale) / 2
        }
        #if DEBUG
        let flipColumnsDrawn = geometry.previewFlipCards
        if flipColumnsDrawn {
            drawFlipTagColumns(
                rawLines: rawLineTexts,
                paddedLines: lines.map(\.text),
                textX: textOriginX,
                textWidth: textAreaWidth,
                tagHeight: bottom - top,
                midY: midY,
                geometry: geometry,
                metrics: m,
                mainInk: mainInk
            )
        }
        #else
        let flipColumnsDrawn = false
        #endif
        if !flipColumnsDrawn {
        for (idx, line) in lines.prefix(centers.count).enumerated() {
            if singleUnit && idx == 1 {
                let font = NSFont.monospacedSystemFont(ofSize: 8, weight: .light)
                let unit = NSAttributedString(string: line.text, attributes: [
                    .font: font, .foregroundColor: unitTextInk,
                    .kern: tracking(for: line.text, font: font, besideKern: m.besideKern, extraKern: unitExtraKern),
                ])
                let size = unit.size()
                let drawX = alignedDrawX(size.width, trailingKern: tracking(for: line.text, font: font, besideKern: m.besideKern, extraKern: unitExtraKern), scale: unitScale)
                withHorizontalScale(unitScale, centreX: drawX + size.width / 2) {
                    unit.draw(at: NSPoint(x: drawX, y: centers[idx] - size.height / 2))
                }
                continue
            }
            #if DEBUG
            let unitIdx = geometry.previewUnitFirst ? 0 : 1
            if geometry.previewSingleUnit && idx == unitIdx {
                let attributed = NSMutableAttributedString()
                for (index, character) in line.text.enumerated() {
                    let size = index == 0 ? geometry.previewUnitFirstFontSize : geometry.previewUnitFontSize
                    let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .light)
                    attributed.append(NSAttributedString(string: String(character), attributes: [
                        .font: font, .foregroundColor: unitTextInk,
                        .kern: tracking(for: line.text, font: font, besideKern: m.besideKern, extraKern: unitExtraKern),
                    ]))
                }
                let size = attributed.size()
                let lastUnitFont = NSFont.monospacedDigitSystemFont(
                    ofSize: line.text.count > 1 ? geometry.previewUnitFontSize : geometry.previewUnitFirstFontSize,
                    weight: .light
                )
                let drawX = alignedDrawX(size.width, trailingKern: tracking(for: line.text, font: lastUnitFont, besideKern: m.besideKern, extraKern: unitExtraKern), scale: unitScale)
                withHorizontalScale(unitScale, centreX: drawX + size.width / 2) {
                    attributed.draw(at: NSPoint(x: drawX, y: centers[idx] - size.height / 2))
                }
                continue
            }
            // The remaining single-unit line is the value: always the number
            // font. Otherwise emphasize-first shrinks later lines to the
            // second-line size, and unit letters to the unit size.
            let lineFont = geometry.previewSingleUnit ? tagFont
                : (idx > 0 && geometry.previewEmphasizeFirstNumber
                    ? NSFont.monospacedSystemFont(ofSize: geometry.previewSecondLineFontSize, weight: .light) : tagFont)
            let unitSize: CGFloat? = geometry.previewEmphasizeFirstNumber && !geometry.previewSingleUnit
                ? geometry.previewUnitFontSize : nil
            #else
            let lineFont = tagFont
            let unitSize: CGFloat? = nil
            #endif
            #if DEBUG
            if geometry.previewFlipCards {
                let flipDigit = flipDigitFont(size: lineFont.pointSize, geometry: geometry)
                let flipUnit = tagUnitLetterFont(lineIndex: idx, geometry: geometry)
                let flipW = measuredFlipTagLineWidth(
                    text: line.text, digitFont: flipDigit, unitFont: flipUnit,
                    besideKern: m.besideKern, extraKern: valueExtraKern
                )
                let flipDrawX = alignedDrawX(flipW, trailingKern: 0, scale: valueScale)
                withHorizontalScale(valueScale, centreX: flipDrawX + flipW / 2) {
                    _ = drawFlipTagLine(
                        text: line.text,
                        rawText: idx < rawLineTexts.count ? rawLineTexts[idx] : line.text,
                        x: flipDrawX, midY: centers[idx],
                        digitFont: flipDigit, unitFont: flipUnit,
                        digitInk: textInk, zeroInk: zeroTextInk, unitInk: unitTextInk, boxInk: flipperBoxInk,
                        besideKern: m.besideKern, extraKern: valueExtraKern,
                        gradientStrength: geometry.previewFlipperGradientStrength,
                        gradientSpread: geometry.previewFlipperGradientSpread,
                        gradientFlipped: geometry.previewFlipperGradientFlipped
                    )
                }
                continue
            }
            #endif
            let lineW = measuredTagLineWidth(
                text: line.text,
                digitFont: lineFont,
                unitFont: tagUnitLetterFont(lineIndex: idx, geometry: geometry),
                besideKern: m.besideKern,
                extraKern: valueExtraKern
            )
            let drawX = alignedDrawX(lineW, trailingKern: tracking(for: line.text, font: lineFont, besideKern: m.besideKern, extraKern: valueExtraKern), scale: valueScale)
            withHorizontalScale(valueScale, centreX: drawX + lineW / 2) {
                drawText(
                    line.text,
                    x: drawX,
                    midY: centers[idx],
                    font: lineFont,
                    ink: textInk,
                    unitInk: unitTextInk,
                    besideKern: m.besideKern,
                    unitSize: unitSize,
                    extraKern: valueExtraKern,
                    unitGap: digitUnitGap
                )
            }
        }
        }
    }

    /// Beside-ring text. Every caller passes the true monospaced light
    /// font, so digits and unit letters (`d`/`h`/`m`/`s`, uppercase and
    /// `%`) share one family, weight and advance — everywhere beside text is
    /// drawn (deal column/tags, lockout stack, Codex split, remaining-time
    /// columns). Centre-of-dial text does not go through here and is unaffected.
    /// Unit segments may take a separate ink via `unitInk` (vertical-tag preview).
    /// Leading padding zeros may take `leadingZeroInk` (lockout stack: grey
    /// zeros before the first significant digit, keeping the last digit plain
    /// so `00S` greys only its first zero).
    /// Monospaced advances are weight-invariant, so `textWidth` (measured in
    /// the caller's font alone) stays correct for layout/centering. A true
    /// monospaced caller font (name contains “mono”) keeps its single
    /// advance for unit letters via `monospacedSystemFont`; a non-mono
    /// caller would take the system font for units at the same weight.
    private static func drawText(
        _ text: String,
        x: CGFloat,
        midY: CGFloat,
        font: NSFont,
        ink: NSColor,
        unitInk: NSColor? = nil,
        leadingZeroInk: NSColor? = nil,
        besideKern: CGFloat,
        unitWeight: NSFont.Weight = .light,
        unitSize: CGFloat? = nil,
        extraKern: CGFloat = 0,
        /// Extra space before each unit letter (lockout stack digit→unit gap).
        unitGap: CGFloat = 0
    ) {
        let unitFont: NSFont = font.fontName.lowercased().contains("mono")
            ? .monospacedSystemFont(ofSize: unitSize ?? font.pointSize, weight: unitWeight)
            : .systemFont(ofSize: unitSize ?? font.pointSize, weight: unitWeight)
        let kern = tracking(for: text, font: font, besideKern: besideKern, extraKern: extraKern)
        let characters = Array(text)
        var leadingZeroIndices: Set<Int> = []
        if leadingZeroInk != nil {
            let digitIndices = characters.indices.filter { characters[$0].isNumber }
            for index in digitIndices.dropLast() {
                guard characters[index] == "0" else { break }
                leadingZeroIndices.insert(index)
            }
        }
        let attributed = NSMutableAttributedString()
        for (index, character) in characters.enumerated() {
            let isUnit = "dhmsDHMS%".contains(character)
            let color: NSColor = isUnit
                ? (unitInk ?? ink)
                : (leadingZeroIndices.contains(index) ? (leadingZeroInk ?? ink) : ink)
            let nextIsUnit = index + 1 < characters.count && "dhmsDHMS%".contains(characters[index + 1])
            attributed.append(NSAttributedString(string: String(character), attributes: [
                .font: isUnit ? unitFont : font,
                .foregroundColor: color,
                .kern: kern + (!isUnit && nextIsUnit ? unitGap : 0),
            ]))
        }
        attributed.draw(at: NSPoint(x: x, y: midY - attributed.size().height / 2))
    }
}
