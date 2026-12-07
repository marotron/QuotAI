import AppKit
import SwiftUI
import QuotAICore

// Simulated state only; this prototype does not access or infer live quota.
@MainActor final class WeeklyGapPrototype: ObservableObject {
    static let shared = WeeklyGapPrototype()
    @Published var variant = 0
    @Published var hours: Double = 26
    @Published var price: Double = 20
    @Published var days: Double = 30
    @Published var pulse = true

    var duration: String {
        let h = Int(hours)
        return h >= 24 ? "\(h / 24)d \(h % 24)h" : "\(h)h"
    }

    var amount: String {
        String(format: "−£%.2f", max(price, 0) * hours / (max(days, 1) * 24))
    }
}

struct WeeklyGapControls: View {
    @ObservedObject var gap = WeeklyGapPrototype.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("WEEKLY GAP PROTOTYPE").font(.caption.bold()).foregroundStyle(.secondary)

            Picker("Variant", selection: $gap.variant) {
                Text("A · Restart").tag(0)
                Text("B · Badge").tag(1)
                Text("C · Stacked").tag(2)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Toggle("Pulse restart circle", isOn: $gap.pulse)
                .toggleStyle(.checkbox)
                .font(.system(size: 11))

            HStack {
                Text("Gap: \(gap.duration)")
                Slider(value: $gap.hours, in: 1...72, step: 1)
            }
            HStack {
                Text("£ / month")
                TextField("Price", value: $gap.price, format: .number).frame(width: 55)
                Text("Days")
                TextField("Days", value: $gap.days, format: .number).frame(width: 42)
            }

            Text("MENU BAR · SIMULATED AT ACTUAL SIZE")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                Text("􀆊  12:51   ●  12:51")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Rectangle()
                    .fill(Color.secondary.opacity(0.35))
                    .frame(width: 1, height: 17)

                WeeklyGapMenuBarStrip(gap: gap)

                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(height: 32)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 5))

            Text("Restart circle = provided AI-restart mark (2 stroke arcs), Codex replaces AI. Cost is time-based, not verified loss.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()
        }
    }
}

struct WeeklyGapMenuBarStrip: View {
    @ObservedObject var gap: WeeklyGapPrototype
    @State private var pulseOn = false

    private let urgent = Color(red: 0.90, green: 0.18, blue: 0.16)

    var body: some View {
        Group {
            switch gap.variant {
            case 1:
                HStack(spacing: 5) {
                    restartMark
                    Text("START")
                        .font(.system(size: 9, weight: .bold))
                    Text(gap.duration)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                    Text(gap.amount)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(urgent, in: RoundedRectangle(cornerRadius: 4))

            case 2:
                HStack(spacing: 4) {
                    restartMark
                    VStack(alignment: .leading, spacing: -1) {
                        Text("START · \(gap.duration)")
                        Text(gap.amount)
                    }
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(urgent)
                }

            default:
                HStack(spacing: 4) {
                    restartMark
                    Text("START")
                        .font(.system(size: 10, weight: .bold))
                    Text(gap.duration)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                    Text(gap.amount)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                }
                .foregroundStyle(urgent)
            }
        }
    }

    private var restartMark: some View {
        Image(nsImage: WeeklyGapRestartIcon.make(size: 18, ink: .systemRed))
            .frame(width: 18, height: 18)
            .opacity(!gap.pulse || pulseOn ? 1.0 : 0.45)
            .scaleEffect(!gap.pulse || pulseOn ? 1.0 : 0.9)
            .animation(
                gap.pulse
                    ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                    : .easeOut(duration: 0.15),
                value: pulseOn
            )
            .onAppear { pulseOn = gap.pulse }
            .onChange(of: gap.pulse) { _, enabled in
                pulseOn = false
                if enabled {
                    DispatchQueue.main.async { pulseOn = true }
                }
            }
    }
}

enum WeeklyGapRestartIcon {
    /// Exact geometry of the provided AI-restart mark: two stroke arcs + matching arrowheads; Codex replaces "AI".
    static func make(size: CGFloat, ink: NSColor) -> NSImage {
        let px = NSSize(width: size, height: size)
        let image = NSImage(size: px, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()

            // Match the reference: bold monoline stroke, heads sit just inside the bounds.
            let inset = rect.insetBy(dx: size * 0.06, dy: size * 0.06)
            let center = CGPoint(x: inset.midX, y: inset.midY)
            let radius = min(inset.width, inset.height) / 2
            let stroke = max(1.5, size * 0.11)
            let headLen = max(4.5, size * 0.28)
            let headWidth = max(4.0, size * 0.26)

            // Codex nearly fills the cycle (stands in for the reference "AI").
            let avatarSide = radius * 1.78
            let avatarBox = NSRect(
                x: center.x - avatarSide / 2,
                y: center.y - avatarSide / 2,
                width: avatarSide,
                height: avatarSide
            )
            BarIcon.drawAvatar(.codex, in: avatarBox, ink: ink)

            // Reference: upper arc ends ~3 o'clock; lower arc ends ~9 o'clock; both clockwise.
            drawStrokeArcArrow(
                ctx: ctx,
                center: center,
                radius: radius,
                startDegrees: 105,
                endDegrees: 5,
                stroke: stroke,
                headLen: headLen,
                headWidth: headWidth,
                ink: ink
            )
            drawStrokeArcArrow(
                ctx: ctx,
                center: center,
                radius: radius,
                startDegrees: 285,
                endDegrees: 185,
                stroke: stroke,
                headLen: headLen,
                headWidth: headWidth,
                ink: ink
            )

            ctx.restoreGState()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Clockwise arc with an open stroke-weight arrowhead like the AI-restart reference.
    private static func drawStrokeArcArrow(
        ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        startDegrees: CGFloat,
        endDegrees: CGFloat,
        stroke: CGFloat,
        headLen: CGFloat,
        headWidth: CGFloat,
        ink: NSColor
    ) {
        let start = radians(startDegrees)
        let end = radians(endDegrees)
        let headSweep = headLen / max(radius, 1)

        ctx.saveGState()
        ctx.setStrokeColor(ink.cgColor)
        ctx.setFillColor(ink.cgColor)
        ctx.setLineWidth(stroke)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Arc stops at the head base so the wedge joins cleanly.
        ctx.addArc(
            center: center,
            radius: radius,
            startAngle: start,
            endAngle: end + headSweep * 0.35,
            clockwise: true
        )
        ctx.strokePath()

        // Filled chevron/wedge pointing along clockwise travel — same visual weight as the stroke.
        let tip = point(center: center, radius: radius, angle: end)
        // Clockwise tangent at tip (direction of travel).
        let tx = sin(end)
        let ty = -cos(end)
        // Outward radial.
        let rx = cos(end)
        let ry = sin(end)

        let base = CGPoint(x: tip.x - tx * headLen, y: tip.y - ty * headLen)
        let left = CGPoint(
            x: base.x - rx * headWidth * 0.5 - tx * stroke * 0.15,
            y: base.y - ry * headWidth * 0.5 - ty * stroke * 0.15
        )
        let right = CGPoint(
            x: base.x + rx * headWidth * 0.5 - tx * stroke * 0.15,
            y: base.y + ry * headWidth * 0.5 - ty * stroke * 0.15
        )

        ctx.move(to: tip)
        ctx.addLine(to: left)
        ctx.addLine(to: right)
        ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func radians(_ degrees: CGFloat) -> CGFloat {
        degrees * .pi / 180
    }

    private static func point(center: CGPoint, radius: CGFloat, angle: CGFloat) -> CGPoint {
        CGPoint(
            x: center.x + radius * cos(angle),
            y: center.y + radius * sin(angle)
        )
    }
}

struct WeeklyGapNotice: View {
    @ObservedObject var gap = WeeklyGapPrototype.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Image(nsImage: WeeklyGapRestartIcon.make(size: 14, ink: .systemRed))
                    .frame(width: 14, height: 14)
                Text("Start a new weekly window").fontWeight(.semibold)
                Spacer()
                Text(gap.amount)
                    .foregroundStyle(.red)
                    .fontWeight(.semibold)
                    .monospacedDigit()
            }
            Text("\(gap.duration) since the previous window ended.")
                .foregroundStyle(.secondary)
            Text("A Codex request may start the next window. Estimate is elapsed subscription cost, not verified loss.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 10))
        .padding(8)
        .background(Color.red.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.red.opacity(0.22)))
        .padding(.top, 4)
    }
}
