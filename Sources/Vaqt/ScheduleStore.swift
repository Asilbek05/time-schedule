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
    private let center = UNUserNotificationCenter.current()

    init() {
        do {
            let location = try ScheduleFile.local()
            schedule = try location.load()
            file = location
        } catch {
            canEdit = false
            self.error = "Saqlangan rejani ochib bo‘lmadi. Faylni tekshirib, Vaqtni qayta oching."
        }

        tick()
        updateFocusTimer()
        minuteTimer = makeTimer(interval: 30) { store in
            store.tick()
            store.syncNotifications()
        }
        syncNotifications()
    }

    @discardableResult
    func save(_ block: TimeBlock) -> Bool {
        updateSchedule { schedule in
            if let index = schedule.blocks.firstIndex(where: { $0.id == block.id }) {
                schedule.blocks[index] = block
            } else {
                schedule.blocks.append(block)
            }
        }
    }

    func toggleCompletion(of block: TimeBlock) {
        var editedBlock = block
        editedBlock.isComplete.toggle()
        save(editedBlock)
    }

    @discardableResult
    func delete(_ block: TimeBlock) -> Bool {
        updateSchedule { $0.blocks.removeAll { $0.id == block.id } }
    }

    func startFocus(for block: TimeBlock? = nil) {
        guard schedule.focus?.isFinished != false else { return }
        let startedAt = Date()
        updateSchedule { schedule in
            let currentBlock = schedule.blocks(on: startedAt).first { $0.isActive(at: startedAt) }
            schedule.focus = FocusSession(
                title: block?.title ?? currentBlock?.title ?? "Fokus vaqti",
                minutes: schedule.focusMinutes, now: startedAt
            )
        }
    }

    func setFocusMinutes(_ minutes: Int) {
        updateSchedule { $0.focusMinutes = minutes }
    }

    func toggleFocusPause() {
        updateSchedule { $0.focus?.togglePause(at: Date()) }
    }

    func clearFocus() {
        updateSchedule { $0.focus = nil }
    }

    func setReminders(_ enabled: Bool) {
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
                self.error = "Bildirishnoma ruxsatini tekshirib bo‘lmadi."
            }
        }
    }

    func refresh() {
        tick()
        syncNotifications()
    }

    @discardableResult
    private func updateSchedule(_ change: (inout Schedule) -> Void) -> Bool {
        guard let file else { return false }
        var updated = schedule
        change(&updated)
        do {
            try file.save(updated)
        } catch {
            self.error = "O‘zgarishni saqlab bo‘lmadi. Diskda bo‘sh joy va yozish ruxsatini tekshiring."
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
        if let focus = schedule.focus, case .running = focus.status {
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
                self.error = "Eslatmani rejalashtirib bo‘lmadi."
            }
        }
    }

    private func desiredReminders(at date: Date) -> [Reminder] {
        guard schedule.reminders, authorization == .authorized || authorization == .provisional else { return [] }
        var reminders = schedule.blocks
            .filter { !$0.isComplete && $0.start > date }
            .sorted { $0.start < $1.start }
            .prefix(48)
            .map { block in
                Reminder(id: "vaqt-block-\(block.id)-\(block.start.timeIntervalSince1970)",
                         date: block.start, title: block.title, body: "Rejadagi vaqt bloki boshlandi.")
            }
        if let focus = schedule.focus, case let .running(until) = focus.status, until > date {
            reminders.append(Reminder(id: "vaqt-focus-\(focus.id)-\(until.timeIntervalSince1970)",
                                      date: until, title: "Fokus yakunlandi", body: focus.title))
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
