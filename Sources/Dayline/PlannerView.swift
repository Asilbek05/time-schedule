import ServiceManagement
import SwiftUI

private let accent = Color(red: 0.37, green: 0.28, blue: 0.87)
// Keep using the property wrapper on SDKs whose SwiftUI macro requires full Xcode.
private typealias LocalState<Value> = SwiftUI.State<Value>

struct PlannerView: View {
    @ObservedObject var store: ScheduleStore
    @LocalState private var chosenDay: Date?
    @LocalState private var page = Page.planner

    private enum Page {
        case planner, editor(BlockDraft), settings
    }

    private var day: Date { chosenDay ?? store.now }
    private var calendar: Calendar { .current }
    private var isToday: Bool { calendar.isDate(day, inSameDayAs: store.now) }

    var body: some View {
        VStack(spacing: 0) {
            switch page {
            case .planner:
                planner
            case let .editor(draft):
                BlockEditor(store: store, draft: draft) { page = .planner }
            case .settings:
                PlannerSettings(store: store) { page = .planner }
            }

            if let error = store.error {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(error).frame(maxWidth: .infinity, alignment: .leading)
                    Button { store.error = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Dismiss error")
                }
                .font(.caption)
                .padding(12)
                .foregroundStyle(Color.primary)
                .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 9))
                .padding([.horizontal, .bottom], 16)
            }
        }
        .frame(width: 368)
        .tint(accent)
        .onAppear { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refresh()
        }
    }

    private var planner: some View {
        let blocks = store.schedule.blocks(on: day)
        return VStack(spacing: 15) {
            HStack {
                Image(systemName: "clock")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(accent, in: RoundedRectangle(cornerRadius: 8))
                Text("Dayline").font(.system(size: 16, weight: .bold))
                Spacer()
                Button {
                    page = .settings
                } label: {
                    Image(systemName: "gearshape").frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Settings")
                .accessibilityLabel("Settings")
            }

            Divider()
            dayHeader

            if blocks.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "calendar").font(.title2).foregroundStyle(accent)
                    Text("No time blocks").font(.system(size: 14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 25)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
            } else {
                HStack(spacing: 10) {
                    let completed = blocks.filter(\.isComplete).count
                    ProgressView(value: Double(completed), total: Double(blocks.count))
                        .accessibilityLabel("Daily progress")
                    Text("\(completed) of \(blocks.count) complete")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(blocks) { block in
                            BlockRow(block: block, active: block.isActive(at: store.now)) {
                                store.toggleCompletion(of: block)
                            } edit: {
                                page = .editor(BlockDraft(day: day, block: block))
                            }
                            .contextMenu {
                                Button("Start Focus") { store.startFocus(for: block) }
                                    .disabled(!store.canEdit || block.isComplete || store.schedule.focus?.isFinished == false)
                            }
                        }
                    }
                }
                .defaultScrollAnchor(.top)
                .frame(height: min(CGFloat(blocks.count) * 58 - 6, 226))
            }

            Button {
                page = .editor(BlockDraft(day: day))
            } label: {
                Label("Add Time Block", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
            }
            .buttonStyle(.bordered)
            .disabled(!store.canEdit)
            .keyboardShortcut("n", modifiers: .command)

            FocusCard(store: store)
        }
        .padding(16)
    }

    private var dayHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(isToday ? "Today’s plan" : "Daily plan")
                    .font(.system(size: 23, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale)))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !isToday {
                Button("Today") { chosenDay = nil }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            HStack(spacing: 0) {
                dayButton("chevron.left", label: "Previous day", offset: -1)
                    .keyboardShortcut(.leftArrow, modifiers: .option)
                dayButton("chevron.right", label: "Next day", offset: 1)
                    .keyboardShortcut(.rightArrow, modifiers: .option)
            }
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func dayButton(_ icon: String, label: String, offset: Int) -> some View {
        Button {
            guard let next = calendar.date(byAdding: .day, value: offset, to: day) else { return }
            chosenDay = calendar.isDate(next, inSameDayAs: store.now) ? nil : next
        } label: {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 27)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct BlockRow: View {
    let block: TimeBlock
    let active: Bool
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(block.category.color)
                .frame(width: 3, height: 27)
                .accessibilityHidden(true)
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(block.title)
                        .font(.system(size: 13, weight: .semibold))
                        .strikethrough(block.isComplete)
                        .lineLimit(1)
                    Text("\(timeLabel(block.start)) – \(timeLabel(block.end)) · \(block.category.name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Edit time block")
            Button(action: toggle) {
                Image(systemName: block.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(block.isComplete ? accent : .secondary)
                    .frame(width: 24, height: 29)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(block.isComplete ? "Mark \(block.title) incomplete" : "Mark \(block.title) complete")
        }
        .padding(.horizontal, 10)
        .background(active ? accent.opacity(0.12) : .primary.opacity(0.038), in: RoundedRectangle(cornerRadius: 9))
    }

    private func timeLabel(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(plannerLocale))
    }
}

private struct FocusCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let focus = store.schedule.focus
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "timer").foregroundStyle(Color(red: 0.76, green: 0.71, blue: 1))
                Text(focus?.isFinished == true ? "Focus complete" : "Focus timer")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                if let focus, !focus.isFinished {
                    Button { store.clearFocus() } label: {
                        Image(systemName: "xmark").padding(4)
                    }
                    .buttonStyle(.plain)
                    .help("End session")
                    .accessibilityLabel("End session")
                }
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(clockText(focus?.remaining(at: store.now) ?? Double(store.schedule.focusMinutes * 60)))
                        .font(.system(size: 32, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                    if let focus {
                        Text(focus.title)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if let focus, !focus.isFinished {
                    actionButton(focus.isPaused ? "Resume" : "Pause", icon: focus.isPaused ? "play.fill" : "pause.fill") {
                        store.toggleFocusPause()
                    }
                } else {
                    Menu {
                        ForEach([15, 25, 45, 60], id: \.self) { minutes in
                            Button("\(minutes) min") { store.setFocusMinutes(minutes) }
                        }
                    } label: {
                        Text("\(store.schedule.focusMinutes) min")
                            .font(.caption.weight(.semibold))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel("Focus duration")
                    .disabled(!store.canEdit)
                    actionButton(focus == nil ? "Start" : "Start again", icon: "play.fill") {
                        store.startFocus()
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(13)
        .background(
            LinearGradient(colors: [Color(red: 0.175, green: 0.12, blue: 0.38), Color(red: 0.091, green: 0.063, blue: 0.20)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 12)
        )
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(red: 0.13, green: 0.08, blue: 0.31))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(red: 0.89, green: 0.86, blue: 1), in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .disabled(!store.canEdit)
    }
}

private struct BlockEditor: View {
    @ObservedObject var store: ScheduleStore
    @LocalState var draft: BlockDraft
    let close: () -> Void
    @LocalState private var confirmDelete = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            PageHeader(title: draft.original == nil ? "New Time Block" : "Edit Time Block", close: close)
            Divider()
            Text("Title").font(.system(size: 13, weight: .semibold))
                .padding(.bottom, -8)
            TextField("Weekly report", text: $draft.title)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Title")
                .focused($titleFocused)
                .onSubmit(save)
            HStack {
                DatePicker("Start", selection: $draft.start, displayedComponents: .hourAndMinute)
                Spacer()
                DatePicker("End", selection: $draft.end, displayedComponents: .hourAndMinute)
            }
            Picker("Category", selection: $draft.category) {
                ForEach(BlockCategory.allCases) { category in
                    Text(category.name).tag(category)
                }
            }
            if !draft.timeIsValid {
                Text("End time must be after the start time on the same day.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Divider()
            if confirmDelete, let block = draft.original {
                Text("Delete “\(block.title)”?")
                HStack {
                    Button("Cancel") { confirmDelete = false }
                    Spacer()
                    Button("Delete", role: .destructive) {
                        if store.delete(block) { close() }
                    }
                }
            } else {
                HStack {
                    if draft.original != nil, store.canEdit {
                        Button { confirmDelete = true } label: { Image(systemName: "trash") }
                            .help("Delete time block")
                            .accessibilityLabel("Delete time block")
                    }
                    Spacer()
                    Button("Save", action: save)
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.canEdit || !draft.isValid)
                }
            }
        }
        .padding(16)
        .onAppear { titleFocused = draft.original == nil }
    }

    private func save() {
        guard !confirmDelete, let block = draft.makeBlock() else { return }
        if store.save(block) { close() }
    }
}

private struct PlannerSettings: View {
    @ObservedObject var store: ScheduleStore
    let close: () -> Void
    @LocalState private var loginStatus = SMAppService.mainApp.status
    @LocalState private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(title: "Settings", close: close)
            Divider()
            Toggle("Reminders", isOn: Binding(
                get: { store.schedule.reminders },
                set: { store.setReminders($0) }
            ))
            .toggleStyle(.switch)
            .disabled(!store.canEdit || store.isChangingReminders)
            Text(store.authorization == .denied
                 ? "Allow Dayline notifications in System Settings."
                 : "Get notified when a time block starts or a focus session ends.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider()
            Toggle("Open at login", isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: setLogin
            ))
            .toggleStyle(.switch)
            if loginStatus == .requiresApproval {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link)
            }
            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }
            Divider()
            Button("Quit Dayline") { NSApplication.shared.terminate(nil) }
        }
        .padding(16)
        .onAppear { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    private func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Couldn’t change this setting. Open Dayline from Applications and try again."
        }
        loginStatus = SMAppService.mainApp.status
    }
}

private struct PageHeader: View {
    let title: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: close) {
                Image(systemName: "chevron.left").frame(width: 24, height: 26)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .accessibilityLabel("Back")
            Text(title).font(.system(size: 18, weight: .bold)).accessibilityAddTraits(.isHeader)
        }
    }
}

private extension BlockCategory {
    var color: Color {
        switch self {
        case .work: accent
        case .study: Color(red: 0.20, green: 0.51, blue: 0.85)
        case .personal: Color(red: 0.14, green: 0.62, blue: 0.47)
        case .breakTime: Color(red: 0.82, green: 0.49, blue: 0.16)
        }
    }
}
