import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class TaskEditorController: NSObject, NSWindowDelegate, ObservableObject {
    private var window: NSWindow?
    private var session: TaskEditorSession?

    func open(_ draft: BlockDraft, store: ScheduleStore, capture: Bool = false) {
        if let window {
            guard session?.isCapturing != true else { return }
            show(window)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 672, height: 536),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.title = draft.original == nil ? "New Task" : "Edit Task"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 620, height: 440)
        window.delegate = self
        let session = TaskEditorSession(draft: draft, store: store)
        session.window = window
        window.contentView = NSHostingView(
            rootView: TaskEditorView(session: session).environment(\.locale, plannerLocale)
        )
        self.window = window
        self.session = session
        window.center()
        show(window)
        if capture {
            Task { @MainActor [weak session] in session?.captureArea() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        session = nil
    }

    private func show(_ window: NSWindow) {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class TaskEditorSession: ObservableObject {
    @Published var draft: BlockDraft
    @Published private(set) var preview: NSImage?
    @Published private(set) var isCapturing = false
    @Published private(set) var isImporting = false
    @Published var message: String?

    weak var window: NSWindow?
    private let store: ScheduleStore
    private var pendingImage: PendingTaskImage?
    private var captureProcess: Process?

    init(draft: BlockDraft, store: ScheduleStore) {
        self.draft = draft
        self.store = store
        if let attachment = draft.attachment, let url = store.attachmentURL(for: attachment) {
            preview = NSImage(contentsOf: url)
        }
    }

    var isBusy: Bool { isImporting || isCapturing }
    var canSave: Bool { store.canEdit && draft.isValid && !isBusy }

    func save() {
        guard canSave else { return }
        if store.save(draft, image: pendingImage) {
            close()
        } else {
            message = store.error ?? "This task is no longer available."
        }
    }

    func delete() {
        guard !isBusy, let block = draft.original else { return }
        if store.delete(block) {
            close()
        } else {
            message = store.error ?? "Couldn’t delete this task."
        }
    }

    func close() { window?.close() }

    func chooseImage() {
        guard !isBusy, let window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window) { [weak self] result in
            guard result == .OK, let url = panel.url else { return }
            Task { @MainActor in self?.importImage { try TaskImageCodec.read(from: url) } }
        }
    }

    func pasteImage() {
        guard !isBusy else { return }
        let clipboard = NSPasteboard.general
        if let data = clipboard.data(forType: .png) ?? clipboard.data(forType: .tiff) {
            importImage { try TaskImageCodec.read(data: data, name: "Clipboard image") }
        } else if let url = clipboard.readObjects(forClasses: [NSURL.self])?.first as? URL, url.isFileURL {
            importImage { try TaskImageCodec.read(from: url) }
        } else {
            message = "Copy a screenshot or image before pasting."
        }
    }

    func receiveDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !isBusy else { return false }
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                isImporting = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
                    let url = item as? URL ?? (item as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                    Task { @MainActor in
                        guard let self else { return }
                        self.isImporting = false
                        if let url, url.isFileURL {
                            self.importImage { try TaskImageCodec.read(from: url) }
                        } else {
                            self.message = "Couldn’t open the dropped image."
                        }
                    }
                }
                return true
            }
            if let identifier = provider.registeredTypeIdentifiers.first(where: { UTType($0)?.conforms(to: .image) == true }) {
                isImporting = true
                provider.loadDataRepresentation(forTypeIdentifier: identifier) { [weak self] data, _ in
                    Task { @MainActor in
                        guard let self else { return }
                        self.isImporting = false
                        if let data {
                            self.importImage { try TaskImageCodec.read(data: data, name: "Dropped image") }
                        } else {
                            self.message = "Couldn’t open the dropped image."
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    func removeImage() {
        guard !isBusy else { return }
        draft.attachment = nil
        pendingImage = nil
        preview = nil
        message = nil
    }

    func captureArea() {
        guard !isBusy, let window else { return }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            message = "Allow Screen Recording for Dayline in System Settings, or paste a screenshot."
            return
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        } catch {
            message = "Couldn’t prepare the screenshot."
            return
        }

        let imageURL = folder.appendingPathComponent("Screenshot.png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-s", "-x", "-t", "png", imageURL.path]
        let diagnostics = Pipe()
        process.standardError = diagnostics
        process.terminationHandler = { [weak self] _ in
            let output = diagnostics.fileHandleForReading.readDataToEndOfFile()
            Task { @MainActor in
                defer { try? FileManager.default.removeItem(at: folder) }
                guard let self else { return }
                self.captureProcess = nil
                self.isCapturing = false
                self.window?.makeKeyAndOrderFront(nil)
                NSApp.activate()
                if FileManager.default.fileExists(atPath: imageURL.path) {
                    self.isImporting = true
                    await self.loadImage { try TaskImageCodec.read(from: imageURL) }
                    self.isImporting = false
                } else if !output.isEmpty {
                    self.message = "Couldn’t capture the screen. Check Screen Recording access or paste a screenshot."
                }
            }
        }
        message = nil
        isCapturing = true
        captureProcess = process
        window.orderOut(nil)
        do {
            try process.run()
        } catch {
            captureProcess = nil
            isCapturing = false
            window.makeKeyAndOrderFront(nil)
            try? FileManager.default.removeItem(at: folder)
            message = "Couldn’t start screen capture."
        }
    }

    private func importImage(_ read: @escaping @Sendable () throws -> PendingTaskImage) {
        guard !isBusy else { return }
        message = nil
        isImporting = true
        Task {
            defer { isImporting = false }
            await loadImage(read)
        }
    }

    private func loadImage(_ read: @escaping @Sendable () throws -> PendingTaskImage) async {
        do {
            let image = try await Task.detached(priority: .userInitiated, operation: read).value
            guard let preview = NSImage(data: image.data) else {
                message = "Couldn’t read that image."
                return
            }
            pendingImage = image
            draft.attachment = image.attachment
            self.preview = preview
            if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                draft.title = "Screenshot"
            }
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Couldn’t open that image."
        }
    }
}
