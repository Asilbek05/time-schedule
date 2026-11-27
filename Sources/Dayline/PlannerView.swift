import SwiftUI

let daylineAccent = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(srgbRed: 0.36, green: 0.83, blue: 0.69, alpha: 1)
        : NSColor(srgbRed: 0.05, green: 0.42, blue: 0.34, alpha: 1)
})

private let mint = Color(red: 0.71, green: 0.94, blue: 0.85)
private let ink = Color(red: 0.05, green: 0.15, blue: 0.18)

// The State property wrapper also works with the standalone macOS command-line tools.
typealias LocalState<Value> = SwiftUI.State<Value>

struct PlannerView: View {
    @ObservedObject var store: ScheduleStore
    @LocalState private var chosenDay: Date?
    @LocalState private var page = Page.dashboard

    private enum Page {
        case dashboard, editor(BlockDraft), modules
    }

    private var calendar: Calendar { .current }
    private var day: Date { chosenDay ?? store.now }
    private var isToday: Bool { calendar.isDate(day, inSameDayAs: store.now) }

    var body: some View {
        VStack(spacing: 0) {
            switch page {
            case .dashboard:
                dashboard
            case let .editor(draft):
                BlockEditor(store: store, draft: draft) { page = .dashboard }
            case .modules:
                ModuleSettingsView(store: store) { page = .dashboard }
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
                .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                .padding([.horizontal, .bottom], 18)
            }
        }
        .frame(width: 392)
        .tint(daylineAccent)
        .onAppear { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refresh()
        }
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 15) {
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
                        Button("Manage Modules") { page = .modules }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(18)
    }

    private var toolbar: some View {
        HStack(spacing: 9) {
            Image(systemName: "clock")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 32, height: 32)
                .background(mint, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            Text("Dayline")
                .font(.system(size: 17, weight: .bold))
            Spacer()
            Button { page = .modules } label: {
                Label("Modules", systemImage: "square.grid.2x2")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .keyboardShortcut(",", modifiers: .command)
        }
    }

    private var dateNavigator: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isToday ? "Today" : "Daily plan")
                        .font(.system(size: 27, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale)))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !isToday {
                    Button("Today") { chosenDay = nil }
                        .buttonStyle(.bordered)
                        .font(.caption.weight(.semibold))
                }
                HStack(spacing: 0) {
                    weekButton("chevron.left", label: "Previous week", offset: -1)
                        .keyboardShortcut(.leftArrow, modifiers: .option)
                    weekButton("chevron.right", label: "Next week", offset: 1)
                        .keyboardShortcut(.rightArrow, modifiers: .option)
                }
                .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 5) {
                ForEach(days, id: \.self) { date in
                    dateCell(date)
                }
            }
        }
    }

    private func dateCell(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: day)
        let hasBlocks = !store.schedule.occurrences(on: date, calendar: calendar).isEmpty
        return Button {
            select(date)
        } label: {
            VStack(spacing: 3) {
                Text(date.formatted(.dateTime.weekday(.abbreviated).locale(plannerLocale)))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : .secondary)
                Text(date.formatted(.dateTime.day().locale(plannerLocale)))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Circle()
                    .fill(hasBlocks ? (selected ? mint : daylineAccent) : .clear)
                    .frame(width: 4, height: 4)
            }
            .foregroundStyle(selected ? .white : .primary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(selected ? ink : Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(plannerLocale)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func weekButton(_ icon: String, label: String, offset: Int) -> some View {
        Button {
            guard let next = calendar.date(byAdding: .day, value: offset * 7, to: day) else { return }
            select(next)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 27, height: 28)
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
        let occurrences = store.schedule.occurrences(on: day)
        let completed = occurrences.filter(\.isComplete).count
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Schedule").font(.headline).accessibilityAddTraits(.isHeader)
                if !occurrences.isEmpty {
                    Text("\(completed)/\(occurrences.count)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(completed) of \(occurrences.count) blocks complete")
                }
                Spacer()
                Button {
                    page = .editor(BlockDraft(day: day))
                } label: {
                    Label("Add Block", systemImage: "plus")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .disabled(!store.canEdit)
                .keyboardShortcut("n", modifiers: .command)
            }
            if occurrences.isEmpty {
                Text("No blocks scheduled")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            } else {
                GeometryReader { geometry in
                    Capsule()
                        .fill(.primary.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Capsule().fill(daylineAccent)
                                .frame(width: geometry.size.width * CGFloat(completed) / CGFloat(occurrences.count))
                        }
                }
                .frame(height: 4)
                .accessibilityHidden(true)
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(occurrences) { occurrence in
                            BlockRow(occurrence: occurrence, active: occurrence.isActive(at: store.now)) {
                                store.toggleCompletion(of: occurrence)
                            } edit: {
                                let block = occurrence.block
                                page = .editor(BlockDraft(day: block.start, block: block))
                            }
                            .contextMenu {
                                if store.schedule.isActive(.focus) {
                                    Button("Start Focus") { store.startFocus(for: occurrence) }
                                        .disabled(!store.canEdit || occurrence.isComplete || store.schedule.focus?.isFinished == false)
                                }
                            }
                        }
                    }
                }
                .frame(height: min(CGFloat(occurrences.count) * 53 - 5, 207))
            }
        }
    }

    private func statusCard<Content: View>(
        _ title: String, icon: String, @ViewBuilder action: () -> Content
    ) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.title2).foregroundStyle(daylineAccent)
            Text(title).font(.headline)
            action()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct BlockRow: View {
    let occurrence: BlockOccurrence
    let active: Bool
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            RoundedRectangle(cornerRadius: 2)
                .fill(occurrence.category.color)
                .frame(width: 3, height: 25)
                .accessibilityHidden(true)
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(occurrence.title)
                            .font(.system(size: 13, weight: .semibold))
                            .strikethrough(occurrence.isComplete)
                            .lineLimit(1)
                        if occurrence.block.repeatRule != .never {
                            Image(systemName: "repeat").font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(occurrence.block.repeatRule.name)
                        }
                    }
                    Text("\(time(occurrence.start)) – \(time(occurrence.end)) · \(occurrence.category.name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Edit block")

            Button(action: toggle) {
                Image(systemName: occurrence.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(occurrence.isComplete ? daylineAccent : .secondary)
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(occurrence.isComplete ? "Mark \(occurrence.title) incomplete" : "Mark \(occurrence.title) complete")
        }
        .padding(.horizontal, 10)
        .background(active ? daylineAccent.opacity(0.14) : .primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
    }

    private func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(plannerLocale))
    }
}

private struct FocusCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let focus = store.schedule.focus
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: "timer").foregroundStyle(mint)
                Text(focus?.isFinished == true ? "Focus complete" : "Focus")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                if let focus, !focus.isFinished {
                    Button { store.clearFocus() } label: {
                        Image(systemName: "xmark").font(.caption.weight(.medium)).frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help("End focus session")
                    .accessibilityLabel("End focus session")
                }
            }
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(clockText(focus?.remaining(at: store.now) ?? Double(store.schedule.focusMinutes * 60)))
                        .font(.system(size: 35, weight: .semibold, design: .monospaced))
                    if let focus {
                        Text(focus.title)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                if let focus, !focus.isFinished {
                    action(focus.isPaused ? "Resume" : "Pause", icon: focus.isPaused ? "play.fill" : "pause.fill") {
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
                    action(focus == nil ? "Start" : "Start again", icon: "play.fill") { store.startFocus() }
                }
            }
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(13)
        .background(
            LinearGradient(colors: [Color(red: 0.09, green: 0.23, blue: 0.23), ink],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 13)
        )
    }

    private func action(_ title: String, icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(mint, in: RoundedRectangle(cornerRadius: 8))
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
            PageHeader(title: draft.original == nil ? "New Block" : "Edit Block", close: close)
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
            Picker("Repeat", selection: $draft.repeatRule) {
                ForEach(BlockRepeat.allCases) { rule in
                    Text(rule.name).tag(rule)
                }
            }
            if let original = draft.original, original.repeatRule != .never {
                Text("Changes apply to the series.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !draft.timeIsValid {
                Text("End time must be after the start time on the same day.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Divider()
            if confirmDelete, let block = draft.original {
                Text(block.repeatRule == .never ? "Delete “\(block.title)”?" : "Delete the “\(block.title)” series?")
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
        .padding(18)
        .onAppear { titleFocused = draft.original == nil }
    }

    private func save() {
        guard !confirmDelete, let block = draft.makeBlock() else { return }
        if store.save(block) { close() }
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
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .accessibilityLabel("Back")
            Text(title).font(.system(size: 19, weight: .semibold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
    }
}

private extension BlockCategory {
    var color: Color {
        switch self {
        case .work: daylineAccent
        case .study: Color(red: 0.24, green: 0.47, blue: 0.80)
        case .personal: Color(red: 0.57, green: 0.36, blue: 0.75)
        case .breakTime: Color(red: 0.80, green: 0.52, blue: 0.16)
        }
    }
}
