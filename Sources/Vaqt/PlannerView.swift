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
                        .accessibilityLabel("Xabarni yopish")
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
                Text("Vaqt").font(.system(size: 16, weight: .bold))
                Spacer()
                Button {
                    page = .settings
                } label: {
                    Image(systemName: "gearshape").frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Sozlamalar")
                .accessibilityLabel("Sozlamalar")
            }

            Divider()
            dayHeader

            if blocks.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "calendar").font(.title2).foregroundStyle(accent)
                    Text("Kuningiz hali bo‘sh").font(.system(size: 14, weight: .semibold))
                    Text("Muhim ish uchun vaqt ajrating.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 25)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
            } else {
                HStack(spacing: 10) {
                    let completed = blocks.filter(\.isComplete).count
                    ProgressView(value: Double(completed), total: Double(blocks.count))
                        .accessibilityLabel("Kun rejasi")
                    Text("\(completed) / \(blocks.count) bajarildi")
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
                        }
                    }
                }
                .defaultScrollAnchor(.top)
                .frame(height: min(CGFloat(blocks.count) * 58 - 6, 226))
            }

            Button {
                page = .editor(BlockDraft(day: day))
            } label: {
                Label("Vaqt bloki qo‘shish", systemImage: "plus")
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
                Text(isToday ? "Bugungi reja" : "Kun rejasi")
                    .font(.system(size: 23, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(day.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(Locale(identifier: "uz_Latn_UZ"))))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !isToday {
                Button("Bugun") { chosenDay = nil }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            HStack(spacing: 0) {
                dayButton("chevron.left", label: "Oldingi kun", offset: -1)
                dayButton("chevron.right", label: "Keyingi kun", offset: 1)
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
            .help("Tahrirlash")
            Button(action: toggle) {
                Image(systemName: block.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(block.isComplete ? accent : .secondary)
                    .frame(width: 24, height: 29)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(block.isComplete ? "Bajarilgan belgisini olib tashlash" : "Bajarildi deb belgilash")
        }
        .padding(.horizontal, 10)
        .background(active ? accent.opacity(0.12) : .primary.opacity(0.038), in: RoundedRectangle(cornerRadius: 9))
    }

    private func timeLabel(_ date: Date) -> String {
        date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                                 locale: Locale(identifier: "uz_Latn_UZ"), timeZone: .current, calendar: .current))
    }
}

private struct FocusCard: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        let focus = store.schedule.focus
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "timer").foregroundStyle(Color(red: 0.76, green: 0.71, blue: 1))
                Text(focus?.isFinished == true ? "Fokus yakunlandi" : "Fokus taymeri")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                if let focus, !focus.isFinished {
                    Button { store.clearFocus() } label: {
                        Image(systemName: "xmark").padding(4)
                    }
                    .buttonStyle(.plain)
                    .help("Seansni tugatish")
                    .accessibilityLabel("Seansni tugatish")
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
                    let isPaused: Bool = {
                        if case .paused = focus.status { return true }
                        return false
                    }()
                    actionButton(isPaused ? "Davom etish" : "Pauza", icon: isPaused ? "play.fill" : "pause.fill") {
                        store.toggleFocusPause()
                    }
                } else {
                    if focus == nil {
                        Menu {
                            ForEach([15, 25, 45, 60], id: \.self) { minutes in
                                Button("\(minutes) daqiqa") { store.setFocusMinutes(minutes) }
                            }
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .accessibilityLabel("Fokus davomiyligi")
                        .disabled(!store.canEdit)
                    }
                    actionButton(focus == nil ? "Boshlash" : "Yangi seans", icon: "play.fill") {
                        if focus == nil {
                            store.startFocus()
                        } else {
                            store.clearFocus()
                        }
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
            PageHeader(title: draft.original == nil ? "Yangi vaqt bloki" : "Blokni tahrirlash", close: close)
            Divider()
            Text("Nima qilasiz?").font(.system(size: 13, weight: .semibold))
                .padding(.bottom, -8)
            TextField("Masalan, haftalik hisobot", text: $draft.title)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Blok nomi")
                .focused($titleFocused)
                .onSubmit(save)
            HStack {
                DatePicker("Boshlanish", selection: $draft.start, displayedComponents: .hourAndMinute)
                Spacer()
                DatePicker("Tugash", selection: $draft.end, displayedComponents: .hourAndMinute)
            }
            Picker("Turkum", selection: $draft.category) {
                ForEach(BlockCategory.allCases) { category in
                    Text(category.name).tag(category)
                }
            }
            if !draft.timeIsValid {
                Text("Tugash vaqti boshlanishdan keyin bo‘lishi kerak.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Divider()
            if confirmDelete, let block = draft.original {
                Text("«\(block.title)» bloki o‘chirilsinmi?")
                HStack {
                    Button("Bekor qilish") { confirmDelete = false }
                    Spacer()
                    Button("O‘chirish", role: .destructive) {
                        if store.delete(block) { close() }
                    }
                }
            } else {
                HStack {
                    if let block = draft.original, store.canEdit {
                        Button { confirmDelete = true } label: { Image(systemName: "trash") }
                            .help("Blokni o‘chirish")
                            .accessibilityLabel("Blokni o‘chirish")
                        if !block.isComplete, store.schedule.focus?.isFinished != false {
                            Button("Fokusni boshlash") {
                                store.startFocus(for: block)
                                close()
                            }
                        }
                    }
                    Spacer()
                    Button("Saqlash", action: save)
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
            PageHeader(title: "Sozlamalar", close: close)
            Divider()
            Toggle("Eslatmalar", isOn: Binding(
                get: { store.schedule.reminders },
                set: { store.setReminders($0) }
            ))
            .toggleStyle(.switch)
            .disabled(!store.canEdit || store.isChangingReminders)
            Text(store.authorization == .denied
                 ? "macOS bildirishnomalarni bloklagan. System Settings → Notifications bo‘limida Vaqtga ruxsat bering."
                 : "Vaqt bloki boshlanganda va fokus seansi tugaganda bildirishnoma oling.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider()
            Toggle("Mac’ga kirganda ochish", isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: setLogin
            ))
            .toggleStyle(.switch)
            if loginStatus == .requiresApproval {
                Button("Login Items sozlamalarini ochish") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link)
            }
            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }
            Divider()
            Button("Vaqtni yopish") { NSApplication.shared.terminate(nil) }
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
            loginError = "Avtomatik ochish sozlamasi saqlanmadi. Vaqtni Applications papkasidan oching."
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
            .accessibilityLabel("Orqaga")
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
