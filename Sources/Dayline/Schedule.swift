import Foundation

enum BlockCategory: String, CaseIterable, Codable, Identifiable {
    case work, study, personal, breakTime

    var id: Self { self }

    var name: String {
        switch self {
        case .work: "Work"
        case .study: "Study"
        case .personal: "Personal"
        case .breakTime: "Break"
        }
    }
}

enum BlockRepeat: String, CaseIterable, Codable, Identifiable {
    case never, daily, weekly

    var id: Self { self }

    var name: String {
        switch self {
        case .never: "Never"
        case .daily: "Every day"
        case .weekly: "Every week"
        }
    }
}

enum TaskStatus: String, CaseIterable, Codable, Identifiable {
    case todo, inProgress, done

    var id: Self { self }

    var name: String {
        switch self {
        case .todo: "To Do"
        case .inProgress: "In Progress"
        case .done: "Done"
        }
    }
}

struct TaskAttachment: Codable, Equatable {
    let id: UUID
    let name: String
}

struct PendingTaskImage: Equatable {
    let attachment: TaskAttachment
    let data: Data
}

struct TimeBlock: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var start: Date
    var end: Date
    var category: BlockCategory
    var isComplete: Bool
    var recurrence: BlockRepeat?
    var completedDays: Set<String>?
    var notes: String?
    var attachment: TaskAttachment?
    var statusOverride: TaskStatus?
    var occurrenceStatuses: [String: TaskStatus]?

    var repeatRule: BlockRepeat { recurrence ?? .never }
    var status: TaskStatus { statusOverride ?? (isComplete ? .done : .todo) }

    func occurrence(on day: Date, calendar: Calendar) -> BlockOccurrence? {
        let selectedDay = calendar.startOfDay(for: day)
        let firstDay = calendar.startOfDay(for: start)
        guard selectedDay >= firstDay else { return nil }
        if selectedDay == firstDay {
            return BlockOccurrence(block: self, start: start, end: end, status: status)
        }

        switch repeatRule {
        case .never: return nil
        case .daily: break
        case .weekly:
            guard calendar.component(.weekday, from: start) == calendar.component(.weekday, from: day) else { return nil }
        }

        let components = calendar.dateComponents([.hour, .minute, .second], from: start)
        guard let time = calendar.date(
            bySettingHour: components.hour ?? 0, minute: components.minute ?? 0,
            second: components.second ?? 0, of: day
        ), calendar.isDate(time, inSameDayAs: day) else { return nil }
        let key = dayKey(for: day, calendar: calendar)
        let occurrenceStatus = occurrenceStatuses?[key] ?? (completedDays?.contains(key) == true ? .done : .todo)
        return BlockOccurrence(
            block: self, start: time, end: time.addingTimeInterval(end.timeIntervalSince(start)),
            status: occurrenceStatus
        )
    }

    mutating func toggleCompletion(on day: Date, calendar: Calendar) {
        guard let occurrence = occurrence(on: day, calendar: calendar) else { return }
        setStatus(occurrence.isComplete ? .todo : .done, on: day, calendar: calendar)
    }

    mutating func setStatus(_ status: TaskStatus, on day: Date, calendar: Calendar) {
        if calendar.isDate(day, inSameDayAs: start) {
            isComplete = status == .done
            statusOverride = status == .inProgress ? status : nil
        } else {
            guard occurrence(on: day, calendar: calendar) != nil else { return }
            let key = dayKey(for: day, calendar: calendar)
            if status == .done {
                if completedDays == nil { completedDays = [] }
                completedDays?.insert(key)
            } else {
                completedDays?.remove(key)
            }
            if status == .inProgress {
                if occurrenceStatuses == nil { occurrenceStatuses = [:] }
                occurrenceStatuses?[key] = status
            } else {
                occurrenceStatuses?.removeValue(forKey: key)
            }
        }
    }

    private func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return "\(components.era ?? 0)-\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }
}

struct BlockOccurrence: Identifiable, Equatable {
    let block: TimeBlock
    let start: Date
    let end: Date
    let status: TaskStatus

    var id: UUID { block.id }
    var title: String { block.title }
    var category: BlockCategory { block.category }
    var isComplete: Bool { status == .done }

    func isActive(at date: Date) -> Bool {
        !isComplete && start <= date && date < end
    }
}

struct BlockDraft {
    var title: String
    var start: Date
    var end: Date
    var category: BlockCategory
    var repeatRule: BlockRepeat
    var notes: String
    var attachment: TaskAttachment?
    var status: TaskStatus
    let original: TimeBlock?
    private(set) var day: Date
    let occurrenceDay: Date?
    private let initialStatus: TaskStatus
    private let calendar: Calendar

    init(day: Date, block: TimeBlock? = nil, occurrence: BlockOccurrence? = nil, now: Date = .now, calendar: Calendar = .current) {
        let block = occurrence?.block ?? block
        self.day = calendar.startOfDay(for: block?.start ?? day)
        self.calendar = calendar
        original = block
        occurrenceDay = occurrence.map { calendar.startOfDay(for: $0.start) }
        title = block?.title ?? ""
        category = block?.category ?? .work
        repeatRule = block?.repeatRule ?? .never
        notes = block?.notes ?? ""
        attachment = block?.attachment
        let startingStatus = occurrence?.status ?? block?.status ?? .todo
        status = startingStatus
        initialStatus = startingStatus

        if let block {
            start = block.start
            end = block.end
        } else {
            let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
            let lastMinute = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: day) ?? day
            let latestStart = lastMinute.addingTimeInterval(-30 * 60)
            let nextQuarter = Date(timeIntervalSince1970: ceil(now.timeIntervalSince1970 / 900) * 900)
            start = calendar.isDate(day, inSameDayAs: now) ? min(nextQuarter, latestStart) : morning
            end = min(start.addingTimeInterval(45 * 60), lastMinute)
        }
    }

    mutating func move(to newDay: Date) {
        func adjusted(_ date: Date) -> Date {
            let clock = calendar.dateComponents([.hour, .minute], from: date)
            return calendar.date(bySettingHour: clock.hour ?? 0, minute: clock.minute ?? 0, second: 0, of: newDay) ?? newDay
        }
        start = adjusted(start)
        end = adjusted(end)
        day = calendar.startOfDay(for: newDay)
    }

    var timeIsValid: Bool {
        end > start && calendar.isDate(start, inSameDayAs: day) && calendar.isDate(end, inSameDayAs: day)
    }

    private var cleanTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValid: Bool {
        timeIsValid && !cleanTitle.isEmpty && !cleanTitle.contains(where: \.isNewline)
    }

    func makeBlock(updating current: TimeBlock? = nil) -> TimeBlock? {
        guard isValid else { return nil }
        let baseline = current ?? original
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = TimeBlock(
            id: baseline?.id ?? UUID(), title: cleanTitle, start: start, end: end,
            category: category, isComplete: baseline?.isComplete ?? false,
            recurrence: repeatRule == .never ? nil : repeatRule,
            completedDays: repeatRule == .never ? nil : baseline?.completedDays,
            notes: cleanNotes.isEmpty ? nil : cleanNotes, attachment: attachment,
            statusOverride: baseline?.statusOverride,
            occurrenceStatuses: repeatRule == .never ? nil : baseline?.occurrenceStatuses
        )
        if baseline == nil || status != initialStatus {
            let targetDay: Date
            if let occurrenceDay, let baseline,
               !calendar.isDate(occurrenceDay, inSameDayAs: baseline.start),
               updated.occurrence(on: occurrenceDay, calendar: calendar) != nil {
                targetDay = occurrenceDay
            } else {
                targetDay = start
            }
            updated.setStatus(status, on: targetDay, calendar: calendar)
        }
        return updated
    }
}

enum FocusStatus: Codable, Equatable {
    case running(until: Date)
    case paused(remaining: TimeInterval)
    case finished
}

struct FocusSession: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let duration: TimeInterval
    var status: FocusStatus

    init(title: String, minutes: Int, now: Date) {
        id = UUID()
        self.title = title
        duration = Double(minutes) * 60
        status = .running(until: now.addingTimeInterval(duration))
    }

    var isFinished: Bool { status == .finished }

    var isPaused: Bool {
        if case .paused = status { return true }
        return false
    }

    func remaining(at date: Date) -> TimeInterval {
        switch status {
        case let .running(until): max(0, until.timeIntervalSince(date))
        case let .paused(remaining): remaining
        case .finished: 0
        }
    }

    mutating func advance(to date: Date) {
        if case .running = status, remaining(at: date) == 0 {
            status = .finished
        }
    }

    mutating func togglePause(at date: Date) {
        advance(to: date)
        switch status {
        case .running: status = .paused(remaining: remaining(at: date))
        case let .paused(remaining): status = .running(until: date.addingTimeInterval(remaining))
        case .finished: break
        }
    }

    mutating func pause(at date: Date) {
        if case .running = status { togglePause(at: date) }
    }
}

enum DaylineModule: String, CaseIterable, Identifiable {
    case planner, focus, reminders

    var id: Self { self }
}

enum ReminderLead: Int, CaseIterable, Codable, Identifiable {
    case atStart = 0, fiveMinutes = 5, tenMinutes = 10, fifteenMinutes = 15

    var id: Self { self }
    var name: String {
        self == .atStart ? "At start" : "\(rawValue) minutes before"
    }

    func fireDate(for start: Date) -> Date {
        start.addingTimeInterval(-Double(rawValue) * 60)
    }
}

struct ModulePreferences: Codable, Equatable {
    var enabled = true
    var planner = true
    var focus = true
    var reminderLead = ReminderLead.atStart
}

struct Schedule: Codable {
    var blocks: [TimeBlock] = []
    var focus: FocusSession?
    var focusMinutes = 25
    var reminders = false
    private var modulePreferences: ModulePreferences?

    var preferences: ModulePreferences {
        get { modulePreferences ?? ModulePreferences() }
        set { modulePreferences = newValue }
    }

    func isEnabled(_ module: DaylineModule) -> Bool {
        switch module {
        case .planner: preferences.planner
        case .focus: preferences.focus
        case .reminders: reminders
        }
    }

    func isActive(_ module: DaylineModule) -> Bool {
        preferences.enabled && isEnabled(module)
    }

    mutating func changePreferences(at date: Date, _ change: (inout ModulePreferences) -> Void) {
        change(&preferences)
        if !isActive(.focus) { focus?.pause(at: date) }
    }

    func occurrences(on day: Date, calendar: Calendar = .current) -> [BlockOccurrence] {
        blocks.compactMap { $0.occurrence(on: day, calendar: calendar) }
            .sorted(by: Self.occursBefore)
    }

    func upcomingOccurrences(after date: Date, calendar: Calendar = .current) -> [BlockOccurrence] {
        let startOfToday = calendar.startOfDay(for: date)
        let horizon = calendar.date(byAdding: .day, value: 14, to: startOfToday) ?? date
        var upcoming: [BlockOccurrence] = []
        for block in blocks {
            if block.repeatRule == .never || block.start >= horizon {
                if let occurrence = block.occurrence(on: block.start, calendar: calendar) {
                    upcoming.append(occurrence)
                }
                continue
            }
            for offset in 0..<14 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
                if let occurrence = block.occurrence(on: day, calendar: calendar) {
                    upcoming.append(occurrence)
                }
            }
        }
        return upcoming.filter { !$0.isComplete && $0.start > date }.sorted(by: Self.occursBefore)
    }

    private static func occursBefore(_ first: BlockOccurrence, _ second: BlockOccurrence) -> Bool {
        first.start == second.start ? first.end < second.end : first.start < second.start
    }
}

struct ScheduleFile {
    let url: URL

    static func local() throws -> Self {
        let folder = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        )
        // The original storage path keeps schedules available when users update.
        return Self(url: folder.appendingPathComponent("Vaqt/schedule.json"))
    }

    func load() throws -> Schedule {
        do {
            return try JSONDecoder().decode(Schedule.self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Schedule()
        }
    }

    func save(_ schedule: Schedule) throws {
        let data = try JSONEncoder().encode(schedule)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    func attachmentURL(for attachment: TaskAttachment) -> URL {
        url.deletingLastPathComponent()
            .appendingPathComponent("Attachments", isDirectory: true)
            .appendingPathComponent(attachment.id.uuidString)
            .appendingPathExtension("png")
    }

    func save(_ schedule: Schedule, adding image: PendingTaskImage?, removing previous: TaskAttachment?) throws {
        if let image {
            let destination = attachmentURL(for: image.attachment)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard !FileManager.default.fileExists(atPath: destination.path) else {
                throw CocoaError(.fileWriteFileExists)
            }
            do {
                try image.data.write(to: destination, options: .atomic)
                try save(schedule)
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        } else {
            try save(schedule)
        }
        if let previous, !schedule.blocks.contains(where: { $0.attachment?.id == previous.id }) {
            try? FileManager.default.removeItem(at: attachmentURL(for: previous))
        }
    }
}
