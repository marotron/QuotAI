import SwiftUI
import QuotAICore

/// Shared favourites row: line 1 note/score/price; list Edit reveals pen + ×; expanded adds tokens/steps.
struct CursorBenchFavoriteRow: View {
    let model: CursorBenchModel
    let note: String
    var isExpanded: Bool
    var isListEditing: Bool
    var isHighlighted: Bool = false
    var showsFocusHint: Bool = false
    /// Green picker badge when this model matches an active deal; nil hides it.
    var dealBadgeLabel: String? = nil
    var onToggleExpand: () -> Void
    var onRemove: () -> Void
    var onNoteChange: (String) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isEditingNote = false
    @State private var draftNote = ""

    static let starPointSize: CGFloat = 9
    private static let trailingControlWidth: CGFloat = 12

    private static let tertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)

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
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Button(action: onToggleExpand) {
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill")
                            .font(.system(size: Self.starPointSize, weight: .semibold))
                            .foregroundStyle(familyColor)
                            .frame(width: 14, height: 14)

                        Text(model.model)
                            .font(.system(size: 10, weight: isHighlighted ? .semibold : .regular))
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

                        if !note.isEmpty, !isEditingNote {
                            noteBadge(note)
                        }
                        if let dealBadgeLabel {
                            dealBadge(dealBadgeLabel)
                        }
                        metricBadge(text: String(format: "%.1f%%", model.score))
                            .layoutPriority(2)
                        metricBadge(text: CursorBenchChartZoom.moneyTickLabel(model.costPerTask))
                            .layoutPriority(2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(showsFocusHint ? "Show details · focus on chart" : "Show details")

                if isListEditing {
                    if isEditingNote {
                        TextField("note", text: $draftNote)
                            .font(.system(size: 9))
                            .textFieldStyle(.plain)
                            .frame(maxWidth: 180)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.primary.opacity(0.06))
                            )
                            .onSubmit(commitNote)
                            .onExitCommand(perform: cancelNoteEdit)
                    }

                    Button {
                        if isEditingNote {
                            commitNote()
                        } else {
                            draftNote = note
                            isEditingNote = true
                        }
                    } label: {
                        Image(systemName: isEditingNote ? "checkmark" : "pencil")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(Self.tertiary)
                            .frame(width: Self.trailingControlWidth, height: Self.trailingControlWidth)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(isEditingNote ? "Save note (empty clears)" : (note.isEmpty ? "Add note" : "Edit note"))
                    .accessibilityLabel(
                        isEditingNote
                            ? "Save note"
                            : (note.isEmpty ? "Add note for \(model.model)" : "Edit note for \(model.model)")
                    )

                    Button(action: onRemove) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(Self.tertiary)
                            .frame(width: Self.trailingControlWidth, height: Self.trailingControlWidth)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Remove from favourites")
                    .accessibilityLabel("Remove \(model.model) from favourites")
                }
            }

            if isExpanded {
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
                            .foregroundStyle(Self.tertiary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 20)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isHighlighted ? Color.primary.opacity(0.06) : Color.clear)
        )
        .onChange(of: isListEditing) { _, editing in
            if !editing {
                cancelNoteEdit()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func noteBadge(_ text: String) -> some View {
        metricBadge(systemName: "tag.fill", text: text, emphasize: true)
            .layoutPriority(1)
    }

    private func dealBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .bold).monospacedDigit())
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color(red: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255)))
            .layoutPriority(2)
    }

    private func metricBadge(
        systemName: String? = nil,
        text: String,
        emphasize: Bool = false
    ) -> some View {
        HStack(spacing: 3) {
            if let systemName {
                Image(systemName: systemName)
                    .font(.system(size: 8, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 9, weight: emphasize ? .medium : .regular).monospacedDigit())
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundStyle(emphasize ? Color.primary : secondaryText)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(
            Capsule().fill(Color.primary.opacity(emphasize ? 0.08 : 0.05))
        )
    }

    private func commitNote() {
        onNoteChange(CursorBenchFavoritesStore.clampNote(draftNote))
        isEditingNote = false
    }

    private func cancelNoteEdit() {
        draftNote = note
        isEditingNote = false
    }
}
