import AppKit
import Charts
import SwiftUI
import QuotAICore

@main
struct HistoryPreviewApp: App {
    @StateObject private var history = QuotaHistoryModel()

    var body: some Scene {
        WindowGroup("QuotAI Quota History Preview") {
            HistoryPopover(history: history)
                .frame(minWidth: 465, idealWidth: 480, maxWidth: 540)
        }
        .defaultSize(width: 480, height: 520)
        .windowResizability(.contentSize)

        MenuBarExtra("Quota History Preview", systemImage: "chart.xyaxis.line") {
            HistoryPopover(history: history)
                .frame(width: 465)
        }
        .menuBarExtraStyle(.window)

        Window("Quota Chart Preview", id: QuotaHistoryModel.detachedWindowID) {
            FittedHistoryScroll {
                HistoryChartWell(history: history, detached: true)
                    .padding(14)
            }
            .frame(minWidth: 430, idealWidth: 650, maxWidth: 900)
            .onAppear { history.detached = true }
            .onDisappear { history.detached = false }
        }
        .defaultSize(width: 650, height: 500)
        .windowResizability(.contentSize)
    }
}

private struct HistoryPopover: View {
    @ObservedObject var history: QuotaHistoryModel
    @Environment(\.openWindow) private var openWindow
    @State private var error: String?

    var body: some View {
        FittedHistoryScroll {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("QuotAI").fontWeight(.semibold)
                    Text("Saved readings preview").foregroundStyle(.secondary)
                    Spacer()
                    Button("Reload", systemImage: "arrow.clockwise") { reload() }
                        .labelStyle(.iconOnly)
                        .help("Reload saved readings from QuotAI")
                }
                Divider()
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
                ForEach(history.windows.filter { $0.current && $0.id.meter != .other }) { window in
                    if let sample = window.trace?.last {
                        CurrentQuotaRow(window: window, sample: sample)
                    }
                }
                if history.detached {
                    Button("Show chart window", systemImage: "macwindow") { openWindow(id: QuotaHistoryModel.detachedWindowID) }
                } else {
                    HistoryChartWell(history: history, detached: false)
                }
            }
            .padding(12)
        }
        .font(.system(size: 12))
        .onAppear { reload() }
    }

    private func reload() {
        do {
            let snapshot = try HistoryPreviewSnapshot.readSnapshot()
            history.reload(from: snapshot.store, accountID: snapshot.accountID, includesCodex: true)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct CurrentQuotaRow: View {
    let window: HistoryWindow
    let sample: PaceHistorySample

    var body: some View {
        let used = min(max(sample.usedPct, 0), 100)
        let elapsed = min(max(sample.elapsedPct, 0), 100)
        let tint: Color = used >= 100 ? .red : used > elapsed + 12 ? .orange : used < elapsed - 12 ? .blue : .green
        VStack(alignment: .leading, spacing: 4) {
            QuotaName(meter: window.id.meter, name: window.meterName, kind: window.kindLabel)
                .fontWeight(.semibold)
            GeometryReader { geometry in
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(tint.opacity(0.20))
                    UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 4)
                        .fill(tint).frame(width: geometry.size.width * used / 100)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack {
                        Text(used.formatted(.number.precision(.fractionLength(0))) + "% used")
                            .foregroundStyle(used >= 20 ? Color.white : Color.primary)
                        Spacer()
                        Text((100 - used).formatted(.number.precision(.fractionLength(0))) + "% left")
                    }
                    .fontWeight(.medium)
                    .padding(.horizontal, 5)
                }
            }
            .frame(height: 16)
            HStack(spacing: 3) {
                let count = window.meterName.contains("5-hour") ? 5 : window.id.meter == .cursor ? 30 : 7
                ForEach(0..<count, id: \.self) { segment in
                    GeometryReader { geometry in
                        Capsule().fill(.quaternary)
                            .overlay(alignment: .leading) {
                                Capsule().fill(.secondary)
                                    .frame(width: geometry.size.width * min(1, max(0, elapsed / 100 * Double(count) - Double(segment))))
                            }
                    }
                }
            }
            .frame(height: 4)
            HStack {
                Text(elapsed.formatted(.number.precision(.fractionLength(0))) + "% elapsed")
                Spacer()
                if let end = window.end { Text("Resets " + end.formatted(.dateTime.day().month(.abbreviated).hour().minute())) }
            }
            .font(.system(size: 10)).foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .padding(8)
        .background(.quaternary.opacity(0.50), in: RoundedRectangle(cornerRadius: 8))
    }
}

