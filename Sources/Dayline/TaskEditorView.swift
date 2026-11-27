import SwiftUI
import UniformTypeIdentifiers

struct TaskEditorView: View {
    @ObservedObject var session: TaskEditorSession
    @LocalState private var dropTargeted = false
    @LocalState private var showImage = false
    @LocalState private var confirmDelete = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(session.draft.original == nil ? "New Task" : "Edit Task")
                .font(.system(size: 27, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 21)

            ScrollView {
                HStack(alignment: .top, spacing: 18) {
                    attachmentPanel.frame(width: 221)
                    fields.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 21)
                .padding(.bottom, 6)
            }

            if let message = session.message {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 21)
            }
            footer
        }
        .padding(.top, 33)
        .padding(.bottom, 15)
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

    private var attachmentPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Attachment").font(.subheadline.weight(.semibold))

            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(dropTargeted ? daylineAccent.opacity(0.17) : .primary.opacity(0.04))
                if let image = session.preview {
                    Button {
                        showImage = true
                    } label: {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Preview attachment")
                    Button(action: session.removeImage) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 25, height: 25)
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
                                .font(.system(size: 29, weight: .light))
                                .foregroundStyle(daylineAccent)
                            Text(session.draft.attachment == nil ? "Drop an image here" : "Image unavailable")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if session.draft.attachment != nil {
                                Button("Remove", action: session.removeImage)
                                    .buttonStyle(.link)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        dropTargeted ? daylineAccent : .primary.opacity(0.13),
                        style: StrokeStyle(lineWidth: 1, dash: session.preview == nil ? [4, 4] : [])
                    )
                    .allowsHitTesting(false)
            }
            .frame(height: 184)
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
            .disabled(session.isBusy)

            HStack {
                Button(action: session.pasteImage) { Label("Paste", systemImage: "clipboard") }
                    .keyboardShortcut("v", modifiers: [.command, .shift])
                    .help("Paste image (⇧⌘V)")
                Spacer()
                Button(action: session.chooseImage) { Label("Choose", systemImage: "folder") }
                    .help("Choose an image file")
            }
            .buttonStyle(.bordered)
            .disabled(session.isBusy)
        }
        .padding(13)
        .glassPanel()
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Title").font(.subheadline.weight(.semibold))
                TextField("Task title", text: $session.draft.title)
                    .textFieldStyle(.plain)
                    .font(.title3.weight(.medium))
                    .padding(8)
                    .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityLabel("Title")
                    .focused($titleFocused)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Description").font(.subheadline.weight(.semibold))
                TextEditor(text: $session.draft.notes)
                    .font(.subheadline)
                    .scrollContentBackground(.hidden)
                    .frame(height: 69)
                    .padding(4)
                    .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityLabel("Description")
            }

            DatePicker("Date", selection: Binding(
                get: { session.draft.day },
                set: { session.draft.move(to: $0) }
            ), displayedComponents: [.date])

            HStack {
                DatePicker("Start", selection: $session.draft.start, displayedComponents: [.hourAndMinute])
                Spacer(minLength: 7)
                DatePicker("End", selection: $session.draft.end, displayedComponents: [.hourAndMinute])
            }

            HStack {
                Picker("Category", selection: $session.draft.category) {
                    ForEach(BlockCategory.allCases) { Text($0.name).tag($0) }
                }
                Picker("Repeat", selection: $session.draft.repeatRule) {
                    ForEach(BlockRepeat.allCases) { Text($0.name).tag($0) }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Status").font(.subheadline.weight(.semibold))
                Picker("Status", selection: $session.draft.status) {
                    ForEach(TaskStatus.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if !session.draft.timeIsValid {
                Text("End must be later than start on the selected date.")
                    .font(.caption).foregroundStyle(.red)
            } else if let original = session.draft.original, original.repeatRule != .never {
                Text("Schedule and details apply to the series.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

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
            Button("Save Task", action: session.save)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!session.canSave)
        }
        .padding(.horizontal, 21)
    }
}
