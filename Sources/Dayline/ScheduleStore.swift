import Foundation
import SwiftUI
import UserNotifications

@MainActor
final class ScheduleStore: ObservableObject {
    @Published private(set) var schedule = Schedule()
    @Published private(set) var now = Date()
    @Published private(set) var authorization: UNAuthorizationStatus = .notDetermined
    @Published private(set) var isChangingReminders = false
    @Published private(set) var canEdit = true
    @Published var error: String?

    private var file: ScheduleFile?
    private var minuteTimer: Timer?
    private var focusTimer: Timer?
    private var notificationTask: Task<Void, Never>?
    private var needsNotificationSync = false
    private var isPreview = false
    private lazy var center = UNUserNotificationCenter.current()

    init() {
        do {
            let location = try ScheduleFile.local()
            schedule = try location.load()
            file = location
        } catch {
            canEdit = false
            self.error = "Couldn’t load your schedule. Restart Dayline to try again."
        }

        tick()
        updateFocusTimer()
        minuteTimer = makeTimer(interval: 60) { store in
            store.tick()
            if store.schedule.isActive(.reminders) { store.syncNotifications() }
        }
        syncNotifications()
    }

    /// An in-memory store for previews. It never touches the disk or schedules notifications.
    init(previewing schedule: Schedule, now: Date) {
        self.schedule = schedule
        self.now = now
        isPreview = true
    }

    @discardableResult
    func save(_ draft: BlockDraft, image: PendingTaskImage?) -> Bool {
        let current = schedule.blocks.first { $0.id == draft.original?.id }
        guard draft.original == nil || current != nil, let block = draft.makeBlock(updating: current),
              image == nil || image?.attachment == block.attachment else { return false }
        return updateSchedule(adding: image, removing: current?.attachment) { schedule in
            if let index = schedule.blocks.firstIndex(where: { $0.id == block.id }) {
                schedule.blocks[index] = block
            } else {
                schedule.blocks.append(block)
            }
        }
    }

    func setStatus(_ status: TaskStatus, for occurrence: BlockOccurrence) {
        updateSchedule { schedule in
            guard let index = schedule.blocks.firstIndex(where: { $0.id == occurrence.id }) else { return }
            schedule.blocks[index].setStatus(status, on: occurrence.start, calendar: .current)
        }
    }

    @discardableResult
    func delete(_ block: TimeBlock) -> Bool {
        let attachment = schedule.blocks.first { $0.id == block.id }?.attachment
        return updateSchedule(removing: attachment) { $0.blocks.removeAll { $0.id == block.id } }
    }

    func attachmentURL(for attachment: TaskAttachment) -> URL? {
        file?.attachmentURL(for: attachment)
    }

    func startFocus(for block: BlockOccurrence? = nil) {
        tick()
        guard schedule.isActive(.focus), schedule.focus?.isFinished != false else { return }
        let startedAt = now
        updateSchedule { schedule in
            let currentBlock = schedule.isActive(.planner)
                ? schedule.occurrences(on: startedAt).first { $0.isActive(at: startedAt) }
                : nil
            schedule.focus = FocusSession(
                title: block?.title ?? currentBlock?.title ?? "Focus session",
                minutes: schedule.focusMinutes, now: startedAt
            )
        }
    }

    func setFocusMinutes(_ minutes: Int) {
        updateSchedule { $0.focusMinutes = minutes }
    }

    func toggleFocusPause() {
        guard schedule.isActive(.focus) else { return }
        updateSchedule { $0.focus?.togglePause(at: Date()) }
    }

    func clearFocus() {
        updateSchedule { $0.focus = nil }
    }

    func setEnabled(_ enabled: Bool) {
        updateSchedule { $0.changePreferences(at: Date()) { $0.enabled = enabled } }
    }

    func setModule(_ module: DaylineModule, enabled: Bool) {
        switch module {
        case .planner: updateSchedule { $0.changePreferences(at: Date()) { $0.planner = enabled } }
        case .focus: updateSchedule { $0.changePreferences(at: Date()) { $0.focus = enabled } }
        case .reminders: setReminders(enabled)
        }
    }

    func setReminderLead(_ lead: ReminderLead) {
        updateSchedule { $0.preferences.reminderLead = lead }
    }

    private func setReminders(_ enabled: Bool) {
        guard !isChangingReminders else { return }
        if !enabled {
            updateSchedule { $0.reminders = false }
            return
        }

        isChangingReminders = true
        Task {
            defer { isChangingReminders = false }
            do {
                let allowed = try await center.requestAuthorization(options: [.alert, .sound])
                authorization = await center.notificationSettings().authorizationStatus
                updateSchedule { $0.reminders = allowed }
            } catch {
                self.error = "Couldn’t check notification permissions."
            }
        }
    }

    func refresh() {
        tick()
        syncNotifications()
    }

    @discardableResult
    private func updateSchedule(
        adding image: PendingTaskImage? = nil, removing previous: TaskAttachment? = nil,
        _ change: (inout Schedule) -> Void
    ) -> Bool {
        guard let file else { return false }
        var updated = schedule
        change(&updated)
        do {
            try file.save(updated, adding: image, removing: previous)
        } catch {
            self.error = "Couldn’t save changes. Check your disk space and try again."
            return false
        }

        schedule = updated
        now = Date()
        updateFocusTimer()
        syncNotifications()
        return true
    }

    private func tick() {
        now = Date()
        guard let focus = schedule.focus, case .running = focus.status, focus.remaining(at: now) == 0 else { return }
        let timestamp = now
        // Expire the clock even if the disk becomes unavailable. The stored deadline
        // lets the next launch reach the same state.
        schedule.focus?.advance(to: timestamp)
        try? file?.save(schedule)
        updateFocusTimer()
    }

    private func updateFocusTimer() {
        let isRunning: Bool
        if schedule.isActive(.focus), let focus = schedule.focus, case .running = focus.status {
            isRunning = true
        } else {
            isRunning = false
        }

        if isRunning, focusTimer == nil {
            focusTimer = makeTimer(interval: 1) { $0.tick() }
        } else if !isRunning {
            focusTimer?.invalidate()
            focusTimer = nil
        }
    }

    private func makeTimer(interval: TimeInterval, action: @escaping @MainActor (ScheduleStore) -> Void) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                if let self { action(self) }
            }
        }
        timer.tolerance = interval * 0.1
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func syncNotifications() {
        guard !isPreview else { return }
        guard canEdit else { return }
        needsNotificationSync = true
        guard notificationTask == nil else { return }
        notificationTask = Task {
            while needsNotificationSync {
                needsNotificationSync = false
                await reconcileNotifications()
            }
            notificationTask = nil
        }
    }

    private func reconcileNotifications() async {
        authorization = await center.notificationSettings().authorizationStatus
        let existing = await center.pendingNotificationRequests()
        let reminders = desiredReminders(at: Date())
        let desiredIDs = Set(reminders.map(\.id))
        let outdated = existing.map(\.identifier).filter { $0.hasPrefix("vaqt-") && !desiredIDs.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: outdated)
        let existingTitles = Dictionary(uniqueKeysWithValues: existing.map { ($0.identifier, $0.content.title) })

        for reminder in reminders where existingTitles[reminder.id] != reminder.title {
            guard !needsNotificationSync else { return }
            let delay = reminder.date.timeIntervalSinceNow
            guard delay >= 1 else { continue }
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            } catch {
                self.error = "Couldn’t schedule a reminder."
            }
        }
    }

    private func desiredReminders(at date: Date) -> [Reminder] {
        guard schedule.isActive(.reminders), authorization == .authorized || authorization == .provisional else { return [] }
        var reminders: [Reminder] = []
        if schedule.isActive(.planner) {
            let lead = schedule.preferences.reminderLead
            for occurrence in schedule.upcomingOccurrences(after: date) {
                let delivery = lead.fireDate(for: occurrence.start)
                guard delivery > date else { continue }
                let body = lead == .atStart
                    ? "Your scheduled time block has started."
                    : "Your time block starts in \(lead.rawValue) minutes."
                reminders.append(Reminder(
                    id: "vaqt-block-\(occurrence.id)-\(occurrence.start.timeIntervalSince1970)-\(lead.rawValue)",
                    date: delivery, title: occurrence.title, body: body
                ))
                if reminders.count == 48 { break }
            }
        }
        if schedule.isActive(.focus), let focus = schedule.focus, case let .running(until) = focus.status, until > date {
            reminders.append(Reminder(id: "vaqt-focus-\(focus.id)-\(until.timeIntervalSince1970)",
                                      date: until, title: "Focus complete", body: focus.title))
        }
        return reminders
    }

    private struct Reminder {
        let id: String
        let date: Date
        let title: String
        let body: String
    }
}
