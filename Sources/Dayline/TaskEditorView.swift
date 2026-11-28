import SwiftUI
import UniformTypeIdentifiers

struct TaskEditorView: View {
    @ObservedObject var session: TaskEditorSession
    @LocalState private var dropTargeted = false
    @LocalState private var showImage = false
    @LocalState private var confirmDelete = false
    @FocusState private var titleFocused: Bool

    private var category: BlockCategory { session.draft.category }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 22)
                .padding(.top, 34)
                .padding(.bottom, 16)

            ScrollView {
                HStack(alignment: .top, spacing: 16) {
                    fields.frame(maxWidth: .infinity, alignment: .leading)
                    attachmentPanel.frame(width: 214)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.automatic)

            if let message = session.message {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 22)
                    .padding(.top, 6)
            }

            Divider().padding(.top, 10)
            footer
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
        }
        .background { PlannerBackdrop() }
        .background(.thickMaterial)
        .tint(daylineAccent)
        .onAppear { titleFocused = session.draft.original == nil }
        .sheet(isPresented: $showImage) {
            if let image = session.preview {
                VStack(alignment: .trailing) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel("Task attachment")
                        .frame(maxWidth: 680, maxHeight: 480)
                    Button("Done") { showImage = false }
                        .keyboardShortcut(.defaultAction)
                }
                .padding(16)
                .frame(minWidth: 420, minHeight: 240)
            }
        }
        .alert("Delete Task?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { session.delete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            if session.draft.original?.repeatRule != BlockRepeat.never {
                Text("This deletes the entire series.")
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 13) {
            IconTile(symbol: category.symbol, color: category.color, size: 44)
                .animation(.snappy, value: category)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.draft.original == nil ? "NEW TASK" : "EDIT TASK")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(category.color)
                    .accessibilityAddTraits(.isHeader)
                TextField("What needs doing?", text: $session.draft.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .semibold))
                    .accessibilityLabel("Title")
                    .focused($titleFocused)
            }
        }
    }

    // MARK: Fields

    private var fields: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack(alignment: .topLeading) {
                if session.draft.notes.isEmpty {
                    Text("Add notes, links or a checklist")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $session.draft.notes)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 9)
                    .accessibilityLabel("Description")
            }
            .frame(height: 78)
            .glassPanel(cornerRadius: 12)
            .sectionCaption("Description")

            VStack(spacing: 0) {
                row("Date", icon: "calendar") {
                    DatePicker("Date", selection: Binding(
                        get: { session.draft.day },
                        set: { session.draft.move(to: $0) }
                    ), displayedComponents: [.date])
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }
                Divider().padding(.leading, 38)
                row("Time", icon: "clock") {
                    HStack(spacing: 6) {
                        DatePicker("Start", selection: $session.draft.start, displayedComponents: [.hourAndMinute])
                            .labelsHidden()
                        Text("–").foregroundStyle(.secondary)
                        DatePicker("End", selection: $session.draft.end, displayedComponents: [.hourAndMinute])
                            .labelsHidden()
                    }
                }
                Divider().padding(.leading, 38)
                row("Repeat", icon: "repeat") {
                    Picker("Repeat", selection: $session.draft.repeatRule) {
                        ForEach(BlockRepeat.allCases) { Text($0.name).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            .glassPanel(cornerRadius: 12)
            .sectionCaption("Schedule")

            HStack(spacing: 6) {
                ForEach(BlockCategory.allCases) { option in
                    categoryChip(option)
                }
            }
            .sectionCaption("Category")

            Picker("Status", selection: $session.draft.status) {
                ForEach(TaskStatus.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .sectionCaption("Status")

            if !session.draft.timeIsValid {
                Label("End must be later than start on the selected date.", systemImage: "exclamationmark.circle")
                    .font(.caption).foregroundStyle(.red)
            } else if let original = session.draft.original, original.repeatRule != .never {
                Label("Schedule and details apply to the series.", systemImage: "repeat")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func row<Content: View>(_ label: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(label).font(.system(size: 13))
            Spacer(minLength: 8)
            content()
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 38)
    }

    private func categoryChip(_ option: BlockCategory) -> some View {
        let selected = option == category
        return Button {
            session.draft.category = option
        } label: {
            Label(option.name, systemImage: option.symbol)
                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .foregroundStyle(selected ? option.color : .secondary)
                .background(selected ? option.color.opacity(0.16) : Color.primary.opacity(0.05), in: Capsule())
                .overlay { Capsule().strokeBorder(selected ? option.color.opacity(0.45) : .clear, lineWidth: 1) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Attachment

    private var attachmentPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(dropTargeted ? daylineAccent.opacity(0.17) : .primary.opacity(0.04))
                if let image = session.preview {
                    Button {
                        showImage = true
                    } label: {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Preview attachment")
                    .accessibilityLabel("Preview attachment")
                    Button(action: session.removeImage) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 24, height: 24)
                            .glassControl()
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                    .accessibilityLabel("Remove attachment")
                    .help("Remove attachment")
                } else {
                    VStack(spacing: 7) {
                        if session.isImporting {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 26, weight: .light))
                                .foregroundStyle(daylineAccent)
                            Text(session.draft.attachment == nil ? "Drop an image here" : "Image unavailable")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            if session.draft.attachment != nil {
                                Button("Remove", action: session.removeImage)
                                    .buttonStyle(.link)
                                    .font(.caption)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        dropTargeted ? daylineAccent : .primary.opacity(0.14),
                        style: StrokeStyle(lineWidth: 1, dash: session.preview == nil ? [4, 4] : [])
                    )
                    .allowsHitTesting(false)
            }
            .frame(height: 170)
            .onDrop(of: [UTType.image.identifier, UTType.fileURL.identifier], isTargeted: $dropTargeted,
                    perform: session.receiveDrop)

            if let attachment = session.draft.attachment, session.preview != nil {
                Text(attachment.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Button(action: session.captureArea) {
                Label("Capture Area", systemImage: "viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(session.isBusy)

            HStack(spacing: 6) {
                Button(action: session.pasteImage) {
                    Label("Paste", systemImage: "doc.on.clipboard").frame(maxWidth: .infinity)
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])
                .help("Paste image (⇧⌘V)")
                Button(action: session.chooseImage) {
                    Label("Choose", systemImage: "folder").frame(maxWidth: .infinity)
                }
                .help("Choose an image file")
            }
            .buttonStyle(.bordered)
            .disabled(session.isBusy)
        }
        .padding(11)
        .glassPanel(cornerRadius: 14)
        .sectionCaption("Attachment")
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 9) {
            if session.draft.original != nil {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .disabled(session.isBusy)
            }
            Spacer()
            Button("Cancel", action: session.close)
                .keyboardShortcut(.cancelAction)
                .controlSize(.large)
            Button(session.draft.original == nil ? "Add Task" : "Save Task", action: session.save)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(!session.canSave)
        }
    }
}
