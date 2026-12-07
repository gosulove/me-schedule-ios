import SwiftUI
import SwiftData

/// New / edit tag sheet (design 09).
struct TagEditorView: View {
    let target: TagEditorTarget
    var onSaved: (Tag) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    @State private var name: String
    @State private var colourHex: String
    @State private var icon: String
    @State private var confirmDelete = false
    private let originalName: String

    init(target: TagEditorTarget, onSaved: @escaping (Tag) -> Void = { _ in }) {
        self.target = target
        self.onSaved = onSaved
        self.originalName = target.tag?.name ?? ""
        _name = State(initialValue: target.tag?.name ?? "")
        _colourHex = State(initialValue: target.tag?.colourHex ?? Seed.hexString(Tokens.tagPalette[0]))
        _icon = State(initialValue: target.tag?.icon ?? Tokens.tagIconChoices[0])
    }

    private var isNew: Bool { target.tag == nil }
    private var nameOK: Bool { TagService.nameIsAvailable(name, excluding: target.tag, in: tags) }
    private var duplicate: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !nameOK
    }
    private var tint: Color { Color(hexString: colourHex) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .background(Tokens.Color.background)
                .zIndex(1)
            ScrollView {
                VStack(spacing: 12) {
                    previewCard
                    colourCard
                    iconCard
                    if !isNew { deleteSection }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Tokens.Color.background.ignoresSafeArea())
        .confirmSheet(
            isPresented: $confirmDelete,
            title: "Delete \(originalName)?",
            message: "Events using this tag will be kept.",
            confirmTitle: "Delete Tag"
        ) {
            if let tag = target.tag { TagService.delete(tag, in: context) }
            dismiss()
        }
    }

    private var topBar: some View {
        ZStack {
            Text(isNew ? "New Tag" : "Edit Tag").font(.system(size: 18, weight: .bold))
            HStack {
                Button { dismiss() } label: {
                    Text("Cancel").font(.system(size: 17)).frame(height: 44)
                }
                .buttonStyle(.plain)
                Spacer()
                Button(action: save) {
                    Text("Save")
                        .font(.system(size: 17))
                        .foregroundStyle(.white)
                        .frame(width: 84, height: 44)
                        .background(Tokens.Color.textPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!nameOK)
                .opacity(nameOK ? 1 : 0.35)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var previewCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(tint)
                IconImage(name: icon, size: 40, tint: .white)
            }
            .frame(width: 84, height: 84)
            TextField("Tag name", text: $name)
                .font(.system(size: 22, weight: .heavy))
                .multilineTextAlignment(.center)
                .frame(height: 50)
                .background(Tokens.Color.fieldFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityLabel("Tag name")
            if duplicate {
                Text("This name is already used.")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.Color.destructive)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var colourCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Colour").font(.system(size: 17)).padding(.horizontal, 12)
            // 8 columns x 2 rows (16 colours); the selected colour has a black ring.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 8), spacing: 4) {
                ForEach(Tokens.tagPalette, id: \.self) { value in
                    let hex = Seed.hexString(value)
                    let selected = hex.lowercased() == colourHex.lowercased()
                    Button { colourHex = hex } label: {
                        ZStack {
                            if selected { Circle().fill(Tokens.Color.textPrimary).frame(width: 44, height: 44) }
                            if selected { Circle().fill(Color.white).frame(width: 40, height: 40) }
                            Circle().fill(Color(hex: value)).frame(width: 38, height: 38)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(hex)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, 7)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var iconCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Icon").font(.system(size: 17)).padding(.horizontal, 12)
            // 8 columns x 5 rows (40 icons).
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 8), spacing: 8) {
                ForEach(Tokens.tagIconChoices, id: \.self) { name in
                    let selected = name == icon
                    Button { icon = name } label: {
                        ZStack {
                            Circle().fill(selected ? tint : Tokens.Color.fieldFill).frame(width: 42, height: 42)
                            IconImage(name: name, size: 20, tint: selected ? .white : Tokens.Color.textPrimary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, 7)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var deleteSection: some View {
        VStack(spacing: 8) {
            Button { confirmDelete = true } label: {
                Text("Delete Tag")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.Color.destructive)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .cardStyle()
            }
            .buttonStyle(.plain)
            Text("Events using this tag are kept.")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.Color.textSecondary)
        }
        .padding(.top, 2)
    }

    private func save() {
        guard nameOK else { return }
        let draft = TagDraft(name: name, colourHex: colourHex, icon: icon)
        let saved: Tag
        if let tag = target.tag {
            TagService.update(tag, with: draft, in: context)
            saved = tag
        } else {
            saved = TagService.create(draft, in: context)
        }
        onSaved(saved)
        dismiss()
    }
}
