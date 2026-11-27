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

struct TimeBlock: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var start: Date
    var end: Date
    var category: BlockCategory
    var isComplete: Bool

    func isActive(at date: Date) -> Bool {
        !isComplete && start <= date && date < end
    }
}

struct BlockDraft {
    var title: String
    var start: Date
    var end: Date
    var category: BlockCategory
    let original: TimeBlock?
    private let day: Date
    private let calendar: Calendar

    init(day: Date, block: TimeBlock? = nil, now: Date = .now, calendar: Calendar = .current) {
        self.day = day
        self.calendar = calendar
        original = block
        title = block?.title ?? ""
        category = block?.category ?? .work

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

    var timeIsValid: Bool {
        end > start && calendar.isDate(start, inSameDayAs: day) && calendar.isDate(end, inSameDayAs: day)
    }

    private var cleanTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValid: Bool {
        timeIsValid && !cleanTitle.isEmpty && !cleanTitle.contains(where: \.isNewline)
    }

    func makeBlock() -> TimeBlock? {
        guard isValid else { return nil }
        return TimeBlock(
            id: original?.id ?? UUID(), title: cleanTitle, start: start, end: end,
            category: category, isComplete: original?.isComplete ?? false
        )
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
}

struct Schedule: Codable {
    var blocks: [TimeBlock] = []
    var focus: FocusSession?
    var focusMinutes = 25
    var reminders = false

    func blocks(on day: Date, calendar: Calendar = .current) -> [TimeBlock] {
        blocks.filter { calendar.isDate($0.start, inSameDayAs: day) }.sorted {
            if $0.start == $1.start { return $0.end < $1.end }
            return $0.start < $1.start
        }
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
}
