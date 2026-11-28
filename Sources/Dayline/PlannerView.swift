import SwiftUI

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
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                dashboard
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            if let error = store.error {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(error).frame(maxWidth: .infinity, alignment: .leading)
                    Button { store.error = nil } label: { Image(systemName: "xmark").font(.caption.weight(.semibold)) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Dismiss error")
                }
                .font(.caption)
                .padding(10)
                .background(.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding([.horizontal, .bottom], 16)
            }
        }
        .frame(width: 400)
        .animation(.snappy(duration: 0.28), value: showModules)
        .background { PlannerBackdrop() }
        .tint(daylineAccent)
        .onAppear { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refresh()
        }
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if !store.schedule.preferences.enabled {
                StatusCard(title: "Dayline is paused", message: "Tasks, focus and reminders are on hold.", icon: "pause.circle") {
                    Button("Resume Dayline") { store.setEnabled(true) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.canEdit)
                }
            } else {
                if store.schedule.isActive(.planner) {
                    dateNavigator
                    if isToday { NowCard(store: store) }
                    taskSection
                }
                if store.schedule.isActive(.focus) {
                    FocusCard(store: store)
                }
                if !store.schedule.isActive(.planner), !store.schedule.isActive(.focus) {
                    StatusCard(title: "Planner and Focus are off", message: "Turn a module back on to see your day.", icon: "square.grid.2x2") {
                        Button("Manage Modules") { showModules = true }.buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(16)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 9) {
            DaylineLogo(size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("Dayline").font(.system(size: 15, weight: .semibold)).tracking(-0.2)
                Text(greeting).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if store.schedule.preferences.enabled, store.schedule.isActive(.planner) {
                headerButton("viewfinder", label: "Capture screenshot as a task", help: "Capture screenshot as a task (⌥⌘S)") {
                    editor.open(BlockDraft(day: day), store: store, capture: true)
                }
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!store.canEdit)
                headerButton("plus", label: "New Task", help: "New Task (⌘N)", tint: true) {
                    editor.open(BlockDraft(day: day), store: store)
                }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(!store.canEdit)
            }
            headerButton("slider.horizontal.3", label: "Modules", help: "Modules (⌘,)") { showModules = true }
                .keyboardShortcut(",", modifiers: .command)
        }
    }

    private var greeting: String {
        switch calendar.component(.hour, from: store.now) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<22: "Good evening"
        default: "Good night"
        }
    }

    private func headerButton(
        _ symbol: String, label: String, help: String, tint: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
                .contentShape(Circle())
                .glassControl(tint: tint ? daylineAccent.opacity(0.35) : nil)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(label)
    }

    // MARK: Week

    private var dateNavigator: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: store.now)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).locale(plannerLocale)))
                        .font(.system(size: 26, weight: .semibold))
                        .tracking(-0.5)
                        .accessibilityAddTraits(.isHeader)
                    Text(isToday
                        ? day.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale))
                        : sameYear
                        ? day.formatted(.dateTime.month(.wide).day().locale(plannerLocale))
                        : day.formatted(.dateTime.month(.wide).day().year().locale(plannerLocale)))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if !isToday {
                    Button { chosenDay = nil } label: {
                        Text("Today")
                            .font(.system(size: 11.5, weight: .semibold))
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .glassControl()
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
                HStack(spacing: 0) {
                    weekButton("chevron.left", label: "Previous week", offset: -1)
                        .keyboardShortcut(.leftArrow, modifiers: .option)
                    weekButton("chevron.right", label: "Next week", offset: 1)
                        .keyboardShortcut(.rightArrow, modifiers: .option)
                }
                .glassControl()
            }
            .animation(.snappy(duration: 0.2), value: isToday)
            HStack(spacing: 2) {
                ForEach(days, id: \.self) { date in dateCell(date) }
            }
            .padding(3)
            .glassPanel(cornerRadius: 14)
        }
    }

    private func dateCell(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: day)
        let today = calendar.isDate(date, inSameDayAs: store.now)
        let tasks = store.schedule.occurrences(on: date, calendar: calendar)
        let open = tasks.contains { !$0.isComplete }
        return Button {
            select(date)
        } label: {
            VStack(spacing: 3) {
                Text(date.formatted(.dateTime.weekday(.abbreviated).locale(plannerLocale)).uppercased())
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(0.3)
                    .foregroundStyle(selected ? daylineAccent : .secondary)
                Text(date.formatted(.dateTime.day().locale(plannerLocale)))
                    .font(.system(size: 15, weight: selected || today ? .bold : .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(selected ? daylineAccent : today ? daylineDawn : .primary)
                Capsule()
                    .fill(tasks.isEmpty ? Color.clear : open ? daylineAccent : Color.secondary.opacity(0.5))
                    .frame(width: tasks.count > 2 ? 12 : 5, height: 3)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(daylineAccent.opacity(0.15))
                        .strokeBorder(daylineAccent.opacity(0.3), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale)))
        .accessibilityValue(tasks.isEmpty ? "No tasks" : "\(tasks.count) tasks")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func weekButton(_ icon: String, label: String, offset: Int) -> some View {
        Button {
            if let next = calendar.date(byAdding: .day, value: offset * 7, to: day) { select(next) }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 27, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(label) (\(offset < 0 ? "⌥←" : "⌥→"))")
        .accessibilityLabel(label)
    }

    private func select(_ date: Date) {
        chosenDay = calendar.isDate(date, inSameDayAs: store.now) ? nil : date
    }

    // MARK: Tasks

    private var taskSection: some View {
        let tasks = store.schedule.occurrences(on: day)
        let completed = tasks.filter(\.isComplete).count
        let visible = tasks.filter { filter == nil || $0.status == filter }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Tasks").font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
                if !tasks.isEmpty {
                    Text("\(completed) of \(tasks.count) done")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 3)
                if !tasks.isEmpty { filterMenu }
            }

            if !tasks.isEmpty {
                GeometryReader { geometry in
                    Capsule().fill(.primary.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(LinearGradient(colors: [daylineAccent, daylineAccent.opacity(0.7)], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(3, geometry.size.width * CGFloat(completed) / CGFloat(tasks.count)))
                                .opacity(completed == 0 ? 0 : 1)
                        }
                }
                .frame(height: 3)
                .animation(.snappy, value: completed)
                .accessibilityHidden(true)
            }

            if visible.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: tasks.isEmpty ? "sun.horizon" : "line.3.horizontal.decrease.circle")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(daylineAccent)
                    Text(tasks.isEmpty ? "No tasks scheduled" : "No matching tasks")
                        .font(.system(size: 13, weight: .semibold))
                    if tasks.isEmpty {
                        Button("Plan this day") { editor.open(BlockDraft(day: day), store: store) }
                            .buttonStyle(.link)
                            .font(.caption)
                            .disabled(!store.canEdit)
                    } else {
                        Button("Show all tasks") { filter = nil }
                            .buttonStyle(.link)
                            .font(.caption)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .glassPanel()
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(visible) { task in
                            taskRow(task)
                        }
                    }
                }
                .scrollIndicators(.never)
                .frame(height: min(CGFloat(visible.count) * 56 - 5, 237))
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter tasks", selection: $filter) {
                Text("All Tasks").tag(TaskStatus?.none)
                ForEach(TaskStatus.allCases) { status in
                    Label(status.name, systemImage: status.symbol).tag(Optional(status))
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal.decrease")
                Text(filter?.name ?? "All")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(filter == nil ? .secondary : daylineAccent)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Filter tasks")
        .accessibilityLabel(filter.map { "Filter tasks, \($0.name)" } ?? "Filter tasks")
    }

    private func taskRow(_ occurrence: BlockOccurrence) -> some View {
        let attachment = occurrence.block.attachment.flatMap { store.attachmentURL(for: $0) }
        let focusAvailable = store.schedule.isActive(.focus)
        return TaskRow(
            occurrence: occurrence, attachment: attachment, active: occurrence.isActive(at: store.now),
            canEdit: store.canEdit
        ) {
            editor.open(BlockDraft(day: day, occurrence: occurrence), store: store)
        } changeStatus: { status in
            withAnimation(.snappy) { store.setStatus(status, for: occurrence) }
        }
        .contextMenu {
            Picker("Status", selection: Binding(
                get: { occurrence.status },
                set: { store.setStatus($0, for: occurrence) }
            )) {
                ForEach(TaskStatus.allCases) { status in Label(status.name, systemImage: status.symbol).tag(status) }
            }
            .pickerStyle(.inline)
            .disabled(!store.canEdit)
            Divider()
            Button("Edit Task…") { editor.open(BlockDraft(day: day, occurrence: occurrence), store: store) }
            if focusAvailable {
                Button("Start Focus") { store.startFocus(for: occurrence) }
                    .disabled(!store.canEdit || occurrence.isComplete || store.schedule.focus?.isFinished == false)
            }
        }
    }
}

// MARK: - Now card

/// What is happening right now, what comes next, and the whole day drawn as one line.
private struct NowCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let now = store.now
        let tasks = store.schedule.occurrences(on: now)
        let active = tasks.first { $0.isActive(at: now) }
        let next = tasks.first { !$0.isComplete && $0.start > now }
        if !tasks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    if let active {
                        content(
                            label: "NOW", title: active.title,
                            detail: "Until \(time(active.end)) · \(durationText(active.end.timeIntervalSince(now))) left",
                            color: active.category.color
                        )
                        Spacer(minLength: 4)
                        if store.schedule.isActive(.focus), store.schedule.focus?.isFinished != false {
                            Button { store.startFocus(for: active) } label: {
                                Label("Focus", systemImage: "timer")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .glassControl(tint: daylineAccent.opacity(0.3))
                            }
                            .buttonStyle(.plain)
                            .disabled(!store.canEdit)
                            .help("Start a focus session for \(active.title)")
                        }
                    } else if let next {
                        content(
                            label: "UP NEXT", title: next.title,
                            detail: "\(time(next.start)) · in \(durationText(next.start.timeIntervalSince(now)))",
                            color: next.category.color
                        )
                        Spacer(minLength: 0)
                    } else if tasks.allSatisfy(\.isComplete) {
                        content(label: "ALL DONE", title: "Every task is complete", detail: "Enjoy the rest of your day.", color: daylineAccent)
                        Spacer(minLength: 0)
                    } else {
                        content(label: "LATER", title: "Nothing else on the clock", detail: "Unfinished tasks are still in your list.", color: daylineDawn)
                        Spacer(minLength: 0)
                    }
                }
                DayLine(tasks: tasks, now: now)
                    .frame(height: 16)
            }
            .padding(12)
            .glassPanel(cornerRadius: 16)
            .accessibilityElement(children: .contain)
        }
    }

    private func content(label: String, title: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            Text(detail)
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(plannerLocale))
    }
}

/// The day as a horizon line: each task is a segment, the sun marks the current time.
private struct DayLine: View {
    let tasks: [BlockOccurrence]
    let now: Date

    var body: some View {
        let first = min(tasks.map(\.start).min() ?? now, now)
        let last = max(tasks.map(\.end).max() ?? now, now)
        let pad = max(15 * 60, last.timeIntervalSince(first) * 0.04)
        let start = first.addingTimeInterval(-pad)
        let span = max(1, last.addingTimeInterval(pad).timeIntervalSince(start))
        GeometryReader { geometry in
            let width = geometry.size.width
            let midY = geometry.size.height / 2
            let x = { (date: Date) in CGFloat(date.timeIntervalSince(start) / span) * width }
            ZStack(alignment: .topLeading) {
                Capsule().fill(.primary.opacity(0.1))
                    .frame(height: 2)
                    .offset(y: midY - 1)
                ForEach(tasks) { task in
                    Capsule()
                        .fill(task.category.color.opacity(task.isComplete ? 0.35 : 0.9))
                        .frame(width: max(4, x(task.end) - x(task.start) - 2), height: 6)
                        .offset(x: x(task.start) + 1, y: midY - 3)
                }
                Circle()
                    .fill(daylineDawn)
                    .frame(width: 10, height: 10)
                    .shadow(color: daylineDawn.opacity(0.8), radius: 4)
                    .overlay { Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1.5) }
                    .offset(x: x(now) - 5, y: midY - 5)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Rows

private struct TaskRow: View {
    let occurrence: BlockOccurrence
    let attachment: URL?
    let active: Bool
    let canEdit: Bool
    let edit: () -> Void
    let changeStatus: (TaskStatus) -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button {
                changeStatus(occurrence.isComplete ? .todo : .done)
            } label: {
                Image(systemName: occurrence.status.symbol)
                    .font(.system(size: 17))
                    .foregroundStyle(occurrence.status == .todo ? Color.secondary : occurrence.status.color)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 30, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canEdit)
            .help(occurrence.isComplete ? "Mark as To Do" : "Mark as Done")
            .accessibilityLabel("Status for \(occurrence.title): \(occurrence.status.name)")
            .accessibilityHint("Toggles Done")
            .accessibilityAction(named: "Mark In Progress") { changeStatus(.inProgress) }

            Button(action: edit) {
                HStack(spacing: 9) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(occurrence.title)
                                .font(.system(size: 13, weight: .semibold))
                                .strikethrough(occurrence.isComplete)
                                .foregroundStyle(occurrence.isComplete ? .secondary : .primary)
                                .lineLimit(1)
                            if occurrence.block.repeatRule != .never {
                                Image(systemName: "repeat")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityLabel(occurrence.block.repeatRule.name)
                            }
                        }
                        HStack(spacing: 5) {
                            Text("\(time(occurrence.start)) – \(time(occurrence.end))").monospacedDigit()
                            if active {
                                badge("Now", color: daylineAccent)
                            } else if occurrence.status == .inProgress {
                                badge("In Progress", color: occurrence.status.color)
                            } else {
                                Text("· \(occurrence.category.name)")
                            }
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if let attachment {
                        TaskThumbnail(url: attachment)
                    } else {
                        IconTile(symbol: occurrence.category.symbol, color: occurrence.category.color, size: 28)
                            .opacity(occurrence.isComplete ? 0.5 : 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 51)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Edit task")
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .background(alignment: .leading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.primary.opacity(active ? 0.085 : 0.045))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(occurrence.category.color.opacity(occurrence.isComplete ? 0.3 : 0.85))
                        .frame(width: 3, height: 22)
                        .padding(.leading, 1)
                }
        }
        .overlay {
            if active {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(daylineAccent.opacity(0.35), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(color.opacity(0.14), in: Capsule())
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
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.primary.opacity(0.08))
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo").foregroundStyle(.secondary)
            }
        }
        .frame(width: 38, height: 30)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5) }
        .task(id: url) {
            thumbnail = await Task.detached(priority: .utility) { TaskImageCodec.preview(at: url, maxPixel: 100) }.value
        }
        .accessibilityLabel("Image attachment")
    }
}

// MARK: - Focus

private struct FocusCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let focus = store.schedule.focus
        let live = focus.map { !$0.isFinished } ?? false
        let total = focus?.duration ?? Double(store.schedule.focusMinutes * 60)
        let remaining = live ? focus?.remaining(at: store.now) ?? total : Double(store.schedule.focusMinutes * 60)
        let progress = focus?.isFinished == true ? 1 : live ? 1 - remaining / max(total, 1) : 0
        HStack(spacing: 11) {
            ZStack {
                Circle().stroke(.primary.opacity(0.1), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(daylineAccent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.9), value: progress)
                Image(systemName: focus?.isFinished == true ? "checkmark" : focus?.isPaused == true ? "pause.fill" : "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(daylineAccent)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(focus?.isFinished == true ? "Focus complete" : live ? focus?.title ?? "Focus" : "Focus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(clockText(remaining))
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.default, value: Int(remaining))
            }
            Spacer(minLength: 2)
            if let focus, live {
                Button { store.clearFocus() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("End focus session")
                .accessibilityLabel("End focus session")
                focusAction(focus.isPaused ? "Resume" : "Pause", icon: focus.isPaused ? "play.fill" : "pause.fill") {
                    store.toggleFocusPause()
                }
            } else {
                Menu {
                    Picker("Focus duration", selection: Binding(
                        get: { store.schedule.focusMinutes },
                        set: { store.setFocusMinutes($0) }
                    )) {
                        ForEach([15, 25, 45, 60], id: \.self) { minutes in Text("\(minutes) minutes").tag(minutes) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    HStack(spacing: 3) {
                        Text("\(store.schedule.focusMinutes) min")
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(daylineAccent)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Focus duration")
                .disabled(!store.canEdit)
                focusAction("Start", icon: "play.fill") { store.startFocus() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(daylineAccent.opacity(live ? 0.1 : 0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassPanel(cornerRadius: 16)
    }

    private func focusAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 11)
                .frame(height: 29)
                .glassControl(tint: daylineAccent.opacity(0.32))
        }
        .buttonStyle(.plain)
        .disabled(!store.canEdit)
    }
}

// MARK: - Shared

struct StatusCard<Action: View>: View {
    let title: String
    let message: String
    let icon: String
    @ViewBuilder let action: () -> Action

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(daylineAccent)
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(message).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            action().padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .glassPanel(cornerRadius: 16)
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
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
                    .glassControl()
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .help("Back (esc)")
            .accessibilityLabel("Back")
            Text(title).font(.system(size: 20, weight: .semibold)).tracking(-0.3).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
    }
}
