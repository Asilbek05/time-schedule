import Foundation
import Testing
@testable import Dayline

struct ScheduleTests {
    @Test
    func testLateNightDraftStaysOnTheSelectedDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tashkent")!
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 23, minute: 59)))
        var draft = BlockDraft(day: day, now: day, calendar: calendar)
        draft.title = "  Report  "
        let block = try #require(draft.makeBlock())
        #expect(block.title == "Report")
        #expect(calendar.isDate(block.start, inSameDayAs: day))
        #expect(calendar.isDate(block.end, inSameDayAs: day))
        #expect(block.end.timeIntervalSince(block.start) == 30 * 60)
        draft.end = draft.start
        #expect(draft.makeBlock() == nil)
    }

    @Test
    func testPausedFocusPreservesRemainingTimeAndFinishesAtItsDeadline() {
        let start = Date(timeIntervalSince1970: 10_000)
        var focus = FocusSession(title: "Study", minutes: 25, now: start)
        focus.togglePause(at: start.addingTimeInterval(60))
        let resume = start.addingTimeInterval(3_600)
        #expect(focus.remaining(at: resume) == 24 * 60)
        focus.togglePause(at: resume)
        focus.advance(to: resume.addingTimeInterval(24 * 60 + 1))
        #expect(focus.isFinished)
    }

    @Test
    func testScheduleRoundTripsAndFiltersByDay() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = ScheduleFile(url: folder.appendingPathComponent("schedule.json"))
        var schedule = try file.load()
        let day = Calendar.current.startOfDay(for: .now).addingTimeInterval(12 * 3_600)
        let morning = TimeBlock(
            id: UUID(), title: "Report", start: day, end: day.addingTimeInterval(1_800),
            category: .work, isComplete: true
        )
        let afternoon = TimeBlock(
            id: UUID(), title: "Reading", start: day.addingTimeInterval(3_600), end: day.addingTimeInterval(5_400),
            category: .study, isComplete: false
        )
        schedule.blocks = [afternoon, morning]
        schedule.focus = FocusSession(title: afternoon.title, minutes: 25, now: day)
        try file.save(schedule)

        let stored = try file.load()
        #expect(stored.occurrences(on: day).map(\.block) == [morning, afternoon])
        #expect(stored.focus == schedule.focus)
        #expect(stored.occurrences(on: day.addingTimeInterval(2 * 86_400)).isEmpty)
    }

    @Test
    func weeklyBlocksKeepLocalTimeAndTrackCompletionPerOccurrence() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 9)))
        let nextWeek = try #require(calendar.date(byAdding: .day, value: 7, to: start))
        let followingWeek = try #require(calendar.date(byAdding: .day, value: 7, to: nextWeek))
        var block = TimeBlock(
            id: UUID(), title: "Weekly plan", start: start, end: start.addingTimeInterval(1_800),
            category: .work, isComplete: false, recurrence: .weekly
        )
        let occurrence = try #require(block.occurrence(on: nextWeek, calendar: calendar))
        #expect(calendar.component(.hour, from: occurrence.start) == 9)
        #expect(occurrence.end.timeIntervalSince(occurrence.start) == 1_800)
        #expect(block.occurrence(on: nextWeek.addingTimeInterval(86_400), calendar: calendar) == nil)
        block.toggleCompletion(on: nextWeek, calendar: calendar)
        #expect(block.occurrence(on: nextWeek, calendar: calendar)?.isComplete == true)
        #expect(block.occurrence(on: followingWeek, calendar: calendar)?.isComplete == false)
        #expect(!block.isComplete)
        var schedule = Schedule()
        schedule.blocks = [block]
        #expect(schedule.upcomingOccurrences(after: start, calendar: calendar).isEmpty)
    }

    @Test
    func changingModulePreferencesPausesFocusWithoutErasingIt() throws {
        let original = Data(#"{"blocks":[],"focusMinutes":25,"reminders":true}"#.utf8)
        var schedule = try JSONDecoder().decode(Schedule.self, from: original)
        #expect(schedule.isActive(.planner))
        #expect(schedule.isActive(.focus))
        #expect(schedule.isActive(.reminders))
        let start = Date(timeIntervalSince1970: 10_000)
        schedule.focus = FocusSession(title: "Study", minutes: 25, now: start)
        schedule.changePreferences(at: start.addingTimeInterval(60)) { $0.enabled = false }
        #expect(!schedule.isActive(.planner))
        #expect(!schedule.isActive(.reminders))
        #expect(schedule.focus?.isPaused == true)
        schedule.changePreferences(at: start.addingTimeInterval(120)) { $0.enabled = true }
        #expect(schedule.isActive(.focus))
        #expect(schedule.isActive(.reminders))
        let pausedFocus = try #require(schedule.focus)
        #expect(pausedFocus.remaining(at: start.addingTimeInterval(120)) == Double(24 * 60))
        let saved = try JSONDecoder().decode(Schedule.self, from: JSONEncoder().encode(schedule))
        #expect(saved.preferences == schedule.preferences)
        #expect(saved.focus == schedule.focus)
    }

    @Test
    func legacyCompletionAndPerOccurrenceStatusSurviveEditing() throws {
        let uuid = UUID()
        let legacy = Data("""
            {"id":"\(uuid)","title":"Old task","start":86400,"end":88200,"category":"work","isComplete":true,"recurrence":"daily"}
            """.utf8)
        var block = try JSONDecoder().decode(TimeBlock.self, from: legacy)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: block.start))
        let later = try #require(calendar.date(byAdding: .day, value: 2, to: block.start))
        #expect(block.status == .done)
        let occurrence = try #require(block.occurrence(on: tomorrow, calendar: calendar))
        var draft = BlockDraft(day: tomorrow, occurrence: occurrence, calendar: calendar)
        draft.status = .inProgress
        draft.notes = "  Reproduce the layout issue.  "
        block.setStatus(.done, on: later, calendar: calendar)
        let updated = try #require(draft.makeBlock(updating: block))
        #expect(updated.notes == "Reproduce the layout issue.")
        #expect(updated.status == .done)
        #expect(updated.occurrence(on: tomorrow, calendar: calendar)?.status == .inProgress)
        #expect(updated.occurrence(on: later, calendar: calendar)?.status == .done)
    }

    @Test
    func savingAnImageAndMovingTaskKeepsItsLocalTime() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = ScheduleFile(url: folder.appendingPathComponent("schedule.json"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tashkent"))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 27)))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        let image = PendingTaskImage(attachment: TaskAttachment(id: UUID(), name: "Screenshot.png"), data: Data([1, 2, 3]))
        var draft = BlockDraft(day: day, now: day.addingTimeInterval(-86_400), calendar: calendar)
        draft.title = "Screenshot"
        draft.attachment = image.attachment
        draft.move(to: tomorrow)
        let block = try #require(draft.makeBlock())
        var schedule = Schedule()
        schedule.blocks = [block]
        try file.save(schedule, adding: image, removing: nil)

        #expect(calendar.isDate(block.start, inSameDayAs: tomorrow))
        #expect(calendar.component(.hour, from: block.start) == 9)
        #expect(try file.load().blocks.first?.attachment == image.attachment)
        #expect(try Data(contentsOf: file.attachmentURL(for: image.attachment)) == image.data)
        schedule.blocks.removeAll()
        try file.save(schedule, adding: nil, removing: image.attachment)
        #expect(!FileManager.default.fileExists(atPath: file.attachmentURL(for: image.attachment).path))
    }

    @Test
    func aFailedScheduleWriteRollsBackTheNewImage() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = ScheduleFile(url: folder.appendingPathComponent("schedule.json", isDirectory: true))
        try FileManager.default.createDirectory(at: file.url, withIntermediateDirectories: true)
        let image = PendingTaskImage(attachment: TaskAttachment(id: UUID(), name: "Screenshot.png"), data: Data([1]))
        #expect(throws: (any Error).self) {
            try file.save(Schedule(), adding: image, removing: nil)
        }
        #expect(!FileManager.default.fileExists(atPath: file.attachmentURL(for: image.attachment).path))
    }
}
