import SwiftUI

let daylineAccent = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(srgbRed: 0.44, green: 0.88, blue: 0.78, alpha: 1)
        : NSColor(srgbRed: 0.06, green: 0.39, blue: 0.34, alpha: 1)
})

private let mint = Color(red: 0.69, green: 0.95, blue: 0.86)
private let ink = Color(red: 0.05, green: 0.16, blue: 0.20)

// The State property wrapper also works with the standalone macOS command-line tools.
typealias LocalState<Value> = SwiftUI.State<Value>

struct PlannerView: View {
    @ObservedObject var store: ScheduleStore
    let editor: TaskEditorController
    @LocalState private var chosenDay: Date?
    @LocalState private var showModules = false
    @LocalState private var filter: TaskStatus?

    private var calendar: Calendar { .current }
    private var day: Date { chosenDay ?? store.now }
    private var isToday: Bool { calendar.isDate(day, inSameDayAs: store.now) }

    var body: some View {
        VStack(spacing: 0) {
            if showModules {
                ModuleSettingsView(store: store) { showModules = false }
            } else {
                dashboard
            }

            if let error = store.error {
                HStack(alignment: .top, spacing: 8) {
                    Label(error, systemImage: "exclamationmark.circle")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button { store.error = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Dismiss error")
                }
                .font(.caption)
                .padding(10)
                .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 11))
                .padding([.horizontal, .bottom], 18)
            }
        }
        .frame(width: 414)
        .background { PlannerBackdrop() }
        .tint(daylineAccent)
        .onAppear { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refresh()
        }
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 14) {
            toolbar
            if !store.schedule.preferences.enabled {
                statusCard("Dayline is paused", icon: "pause.circle") {
                    Button("Resume Dayline") { store.setEnabled(true) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.canEdit)
                }
            } else {
                if store.schedule.isActive(.planner) {
                    dateNavigator
                    scheduleSection
                }
                if store.schedule.isActive(.focus) {
                    FocusCard(store: store)
                }
                if !store.schedule.isActive(.planner), !store.schedule.isActive(.focus) {
                    statusCard("Planner and Focus are off", icon: "square.grid.2x2") {
                        Button("Manage Modules") { showModules = true }.buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(17)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(ink)
                .frame(width: 32, height: 32)
                .background(
                    LinearGradient(colors: [.white, mint], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .accessibilityHidden(true)
            Text("Dayline").font(.system(size: 16, weight: .semibold))
            Spacer()
            Button { showModules = true } label: {
                Label("Modules", systemImage: "square.grid.2x2")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 11)
                    .frame(height: 31)
                    .glassControl()
            }
            .buttonStyle(.plain)
            .keyboardShortcut(",", modifiers: .command)
        }
    }

    private var dateNavigator: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 9) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).locale(plannerLocale)))
                        .font(.system(size: 30, weight: .semibold))
                        .tracking(-0.55)
                        .accessibilityAddTraits(.isHeader)
                    Text(day.formatted(.dateTime.month(.wide).day().year().locale(plannerLocale)))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if !isToday {
                    Button { chosenDay = nil } label: {
                        Text("Today")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 9)
                            .frame(height: 28)
                            .glassControl()
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 0) {
                    weekButton("chevron.left", label: "Previous week", offset: -1)
                        .keyboardShortcut(.leftArrow, modifiers: .option)
                    weekButton("chevron.right", label: "Next week", offset: 1)
                        .keyboardShortcut(.rightArrow, modifiers: .option)
                }
                .glassControl()
            }
            HStack(spacing: 3) {
                ForEach(days, id: \.self) { date in dateCell(date) }
            }
            .padding(4)
            .glassPanel(cornerRadius: 13)
        }
    }

    private func dateCell(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: day)
        let hasTasks = !store.schedule.occurrences(on: date, calendar: calendar).isEmpty
        return Button {
            select(date)
        } label: {
            VStack(spacing: 3) {
                Text(date.formatted(.dateTime.weekday(.abbreviated).locale(plannerLocale)))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(date.formatted(.dateTime.day().locale(plannerLocale)))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Circle()
                    .fill(hasTasks ? daylineAccent : .clear)
                    .frame(width: 4, height: 4)
            }
            .foregroundStyle(selected ? daylineAccent : .primary)
            .frame(maxWidth: .infinity, minHeight: 49)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(daylineAccent.opacity(0.14))
                        .strokeBorder(daylineAccent.opacity(0.25), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func weekButton(_ icon: String, label: String, offset: Int) -> some View {
        Button {
            if let next = calendar.date(byAdding: .day, value: offset * 7, to: day) { select(next) }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 26, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private func select(_ date: Date) {
        chosenDay = calendar.isDate(date, inSameDayAs: store.now) ? nil : date
    }

    private var scheduleSection: some View {
        let tasks = store.schedule.occurrences(on: day)
        let completed = tasks.filter(\.isComplete).count
        let visible = tasks.filter { filter == nil || $0.status == filter }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tasks").font(.headline).accessibilityAddTraits(.isHeader)
                    if !tasks.isEmpty {
                        Text("\(completed) of \(tasks.count) done")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 3)
                if !tasks.isEmpty { filterMenu }
                Button {
                    editor.open(BlockDraft(day: day), store: store, capture: true)
                } label: {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 31, height: 31)
                        .glassControl()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Capture screenshot as a task")
                .help("Capture screenshot as a task")
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!store.canEdit)
                Button {
                    editor.open(BlockDraft(day: day), store: store)
                } label: {
                    Label("New Task", systemImage: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10)
                        .frame(height: 31)
                        .glassControl(tint: daylineAccent.opacity(0.32))
                }
                .buttonStyle(.plain)
                .keyboardShortcut("n", modifiers: .command)
                .disabled(!store.canEdit)
            }

            if !tasks.isEmpty {
                GeometryReader { geometry in
                    Capsule().fill(.primary.opacity(0.09))
                        .overlay(alignment: .leading) {
                            Capsule().fill(daylineAccent)
                                .frame(width: geometry.size.width * CGFloat(completed) / CGFloat(tasks.count))
                        }
                }
                .frame(height: 3)
                .accessibilityHidden(true)
            }

            if visible.isEmpty {
                Label(tasks.isEmpty ? "No tasks scheduled" : "No matching tasks", systemImage: "tray")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .glassPanel()
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(visible) { task in
                            taskRow(task)
                        }
                    }
                }
                .frame(height: min(CGFloat(visible.count) * 59 - 6, 230))
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter tasks", selection: $filter) {
                Text("All Tasks").tag(TaskStatus?.none)
                ForEach(TaskStatus.allCases) { status in Text(status.name).tag(Optional(status)) }
            }
        } label: {
            Image(systemName: filter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                .font(.system(size: 15, weight: .medium))
                .frame(minWidth: 24)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(filter?.name ?? "Filter tasks")
        .accessibilityLabel(filter.map { "Filter tasks, \($0.name)" } ?? "Filter tasks")
    }

    private func taskRow(_ occurrence: BlockOccurrence) -> some View {
        let attachment = occurrence.block.attachment.flatMap { store.attachmentURL(for: $0) }
        return TaskRow(occurrence: occurrence, attachment: attachment, active: occurrence.isActive(at: store.now)) {
            editor.open(BlockDraft(day: day, occurrence: occurrence), store: store)
        } changeStatus: { status in
            store.setStatus(status, for: occurrence)
        }
        .contextMenu {
            if store.schedule.isActive(.focus) {
                Button("Start Focus") { store.startFocus(for: occurrence) }
                    .disabled(!store.canEdit || occurrence.isComplete || store.schedule.focus?.isFinished == false)
            }
        }
    }

    private func statusCard<Content: View>(
        _ title: String, icon: String, @ViewBuilder action: () -> Content
    ) -> some View {
        VStack(spacing: 9) {
            Image(systemName: icon).font(.title2).foregroundStyle(daylineAccent)
            Text(title).font(.headline)
            action()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .glassPanel()
    }
}

private struct TaskRow: View {
    let occurrence: BlockOccurrence
    let attachment: URL?
    let active: Bool
    let edit: () -> Void
    let changeStatus: (TaskStatus) -> Void

    var body: some View {
        HStack(spacing: 7) {
            Button(action: edit) {
                HStack(spacing: 8) {
                    if let attachment {
                        TaskThumbnail(url: attachment)
                    } else {
                        Image(systemName: occurrence.category.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(occurrence.category.color)
                            .frame(width: 30, height: 30)
                            .background(occurrence.category.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(occurrence.title)
                                .font(.system(size: 13, weight: .semibold))
                                .strikethrough(occurrence.isComplete)
                                .lineLimit(1)
                            if occurrence.block.repeatRule != .never {
                                Image(systemName: "repeat")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .accessibilityLabel(occurrence.block.repeatRule.name)
                            }
                        }
                        Text("\(time(occurrence.start)) – \(time(occurrence.end))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 53)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Edit task")

            Menu {
                ForEach(TaskStatus.allCases) { status in
                    Button { changeStatus(status) } label: {
                        Label(status.name, systemImage: status.symbol)
                    }
                }
            } label: {
                Label(occurrence.status.name, systemImage: occurrence.status.symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(occurrence.status == .todo ? .secondary : occurrence.status.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .background(occurrence.status.color.opacity(0.10), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Status for \(occurrence.title): \(occurrence.status.name)")
        }
        .padding(.horizontal, 8)
        .background(.primary.opacity(active ? 0.09 : 0.045), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            if active {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(daylineAccent.opacity(0.31), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(plannerLocale))
    }
}

private struct TaskThumbnail: View {
    let url: URL
    @LocalState private var thumbnail: CGImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(.primary.opacity(0.08))
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo").foregroundStyle(.secondary)
            }
        }
        .frame(width: 35, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .task(id: url) {
            thumbnail = await Task.detached(priority: .utility) { TaskImageCodec.preview(at: url, maxPixel: 100) }.value
        }
        .accessibilityLabel("Image attachment")
    }
}

private struct FocusCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let focus = store.schedule.focus
        HStack(spacing: 9) {
            Image(systemName: "timer")
                .font(.system(size: 19, weight: .light))
                .foregroundStyle(daylineAccent)
                .frame(width: 34, height: 34)
                .background(daylineAccent.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(focus?.isFinished == true ? "Focus complete" : focus?.title ?? "Focus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(clockText(focus?.remaining(at: store.now) ?? Double(store.schedule.focusMinutes * 60)))
                    .font(.system(size: 24, weight: .semibold, design: .monospaced))
            }
            Spacer(minLength: 2)
            if let focus, !focus.isFinished {
                Button { store.clearFocus() } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.medium))
                        .frame(width: 24, height: 27)
                }
                .buttonStyle(.plain)
                .help("End focus session")
                .accessibilityLabel("End focus session")
                focusAction(focus.isPaused ? "Resume" : "Pause", icon: focus.isPaused ? "play.fill" : "pause.fill") {
                    store.toggleFocusPause()
                }
            } else {
                Menu {
                    ForEach([15, 25, 45, 60], id: \.self) { minutes in
                        Button("\(minutes) min") { store.setFocusMinutes(minutes) }
                    }
                } label: {
                    Text("\(store.schedule.focusMinutes) min").font(.caption.weight(.semibold))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("Focus duration")
                .disabled(!store.canEdit)
                focusAction("Start", icon: "play.fill") { store.startFocus() }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(daylineAccent.opacity(0.06), in: RoundedRectangle(cornerRadius: 15))
        .glassPanel()
    }

    private func focusAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10)
                .frame(height: 29)
                .glassControl(tint: daylineAccent.opacity(0.3))
        }
        .buttonStyle(.plain)
        .disabled(!store.canEdit)
    }
}

struct PageHeader: View {
    let title: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Button(action: close) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 29, height: 29)
                    .glassControl()
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .accessibilityLabel("Back")
            Text(title).font(.system(size: 20, weight: .semibold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
    }
}

private extension TaskStatus {
    var symbol: String {
        switch self {
        case .todo: "circle"
        case .inProgress: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .todo: .secondary
        case .inProgress: Color(nsColor: .systemBlue)
        case .done: daylineAccent
        }
    }
}

private extension BlockCategory {
    var color: Color {
        switch self {
        case .work: daylineAccent
        case .study: Color(nsColor: .systemBlue)
        case .personal: Color(nsColor: .systemPurple)
        case .breakTime: Color(nsColor: .systemOrange)
        }
    }

    var symbol: String {
        switch self {
        case .work: "briefcase"
        case .study: "book"
        case .personal: "person"
        case .breakTime: "cup.and.saucer"
        }
    }
}
