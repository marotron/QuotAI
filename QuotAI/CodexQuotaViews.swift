import AppKit
import SwiftUI
import QuotAICore

struct CodexAccountSettings: View {
    @ObservedObject var store: CodexQuotaStore
    var recordQuotaHistory: Bool
    var canTrimHistory: Bool
    var trimHistory: () throws -> Void

    @State private var confirmsHistoryTrim = false
    @State private var historyTrimMessage: String?
    @AppStorage(CodexBillingCycleDates.renewalDateDefaultsKey) private var planRenewalInterval: Double = 0

    private static let renewalHelp = "Find your plan’s auto-renewal date in ChatGPT → Settings → Billing. QuotAI uses this date to show the monthly billing cycle."

    var body: some View {
        Section {
            Toggle("Enable Codex quota", isOn: $store.enabled)
            if store.enabled {
                if let email = store.email { Text(email).foregroundStyle(.secondary).textSelection(.enabled) }
                if let error = store.error { Text(error).foregroundStyle(.orange) }
                settingsRow(help: "Sign in through your browser. QuotAI stores its credentials in Keychain and leaves your existing Codex login unchanged.") {
                    HStack {
                        if store.isSigningIn {
                            ProgressView().controlSize(.small)
                            Button("Cancel sign-in") { store.cancelSignIn() }
                        } else {
                            Button(store.requiresSignIn ? "Sign in to Codex…" : "Sign in to another account…") { store.signIn() }
                                .disabled(store.isRefreshing)
                        }
                        if !store.requiresSignIn {
                            Button("Disconnect") { store.disconnect() }
                                .disabled(store.isRefreshing)
                        }
                    }
                }

                settingsRow(help: "Record closed 5-hour periods for expandable details in History → Events and the live current-week 5-hour list. Turning this off or disconnecting stops new records and keeps ratio history.") {
                    Toggle("Track Codex 5h→7d ratio (experimental)", isOn: $store.trackFiveHourWeeklyRatio)
                        .disabled(!recordQuotaHistory)
                }

                if !store.requiresSignIn {
                    settingsRow(help: historyTrimMessage
                        ?? "Keep the current and previous Codex weeks. New readings continue to be saved when quota history is on.") {
                        Button("Trim older Codex history…") { confirmsHistoryTrim = true }
                            .disabled(!canTrimHistory)
                    }
                    .confirmationDialog("Trim older Codex history?", isPresented: $confirmsHistoryTrim, titleVisibility: .visible) {
                        Button("Trim history", role: .destructive) {
                            do {
                                try trimHistory()
                                historyTrimMessage = "Kept the current and previous Codex weeks."
                            } catch {
                                historyTrimMessage = "Could not finish trimming Codex history. You can try again."
                            }
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This permanently removes older Codex weekly readings, window observations, and ratio records for this account.")
                    }
                }

                if planRenewalInterval > 0 {
                    settingsRow(help: Self.renewalHelp) {
                        DatePicker(
                            "Plan auto-renewal date",
                            selection: renewalDateBinding,
                            displayedComponents: .date
                        )
                    }
                    settingsRow(help: "Leave monthly billing dates unavailable.") {
                        Button("Clear plan auto-renewal date") {
                            planRenewalInterval = 0
                        }
                    }
                } else {
                    settingsRow(help: Self.renewalHelp) {
                        Button("Set plan auto-renewal date…") {
                            planRenewalInterval = Calendar.current.date(
                                byAdding: .month, value: 1, to: Date()
                            )?.timeIntervalSince1970 ?? Date().timeIntervalSince1970
                        }
                    }
                }
            }
        } header: { Text("Codex") }
    }

    private var renewalDateBinding: Binding<Date> {
        Binding(
            get: {
                Date(timeIntervalSince1970: planRenewalInterval)
            },
            set: { date in
                planRenewalInterval = Calendar.current.startOfDay(for: date).timeIntervalSince1970
            }
        )
    }
}

struct CodexDisplaySettings: View {
    @ObservedObject var store: CodexQuotaStore
    var showsRings: Bool

    @AppStorage(RingIcon.Reading.codexSplitKey) private var combineRings = true
    @AppStorage(RingIcon.Reading.codexExpandIdleKey) private var expandIdleWeeklyRing = true
    @AppStorage(RingIcon.WaitMotifStyle.storageKey) private var waitMotifStyle: RingIcon.WaitMotifStyle = .mugCountdown

    var body: some View {
        if store.enabled || showsRings {
            Section("Codex") {
                if store.enabled {
                    Toggle("Show Codex windows in menu bar", isOn: $store.showInMenuBar)
                    settingsRow(help: "Keep the 5-hour window out of the menu bar and dropdown until the last quota read shows used % > 0 or remaining under ≈5 hours (local countdown alone does not count).") {
                        Toggle("Hide 5-hour window until started", isOn: $store.hideUnstartedFiveHourWindow)
                    }
                    settingsRow(help: "How an exhausted 5-hour window renders in Rings: the mug wait motif with its beside countdown, the mug alone, or the ordinary dial.") {
                        LabeledContent("5-hour wait motif") {
                            Picker("5-hour wait motif", selection: $waitMotifStyle) {
                                ForEach(RingIcon.WaitMotifStyle.allCases, id: \.self) { style in
                                    Text(style.pickerTitle).tag(style)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                }
                if showsRings {
                    Toggle("Combine Codex 5-hour and weekly dials", isOn: $combineRings)
                    if combineRings {
                        settingsRow(help: "Expand the weekly ring to 360° until the 5-hour window starts.") {
                            Toggle("Use full weekly ring while 5-hour is idle", isOn: $expandIdleWeeklyRing)
                        }
                    }
                }
            }
        }
    }
}

struct CodexPanelSection: View {
    @ObservedObject var store: CodexQuotaStore

    var body: some View {
        if store.enabled {
            VStack(alignment: .leading, spacing: 5) {
                if store.requiresSignIn || store.isSigningIn {
                    HStack {
                        Text(store.isSigningIn ? "Complete sign-in in your browser" : "Sign in to see Codex quota")
                        Spacer()
                        Button(store.isSigningIn ? "Cancel" : "Sign in…") {
                            if store.isSigningIn { store.cancelSignIn() } else { store.signIn() }
                        }
                    }.font(.system(size: 11))
                }
                if !store.requiresSignIn, !store.isRefreshing, store.windows.isEmpty {
                    Text("No quota windows available").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                // Refresh failures surface once in the panel notice stack; keep sign-in errors here.
                if store.requiresSignIn, let error = store.error {
                    Text(error).font(.system(size: 11)).foregroundStyle(.orange)
                }
            }
        }
    }

}
