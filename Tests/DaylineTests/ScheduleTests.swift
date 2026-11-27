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
        #expect(stored.blocks(on: day) == [morning, afternoon])
        #expect(stored.focus == schedule.focus)
        #expect(stored.blocks(on: day.addingTimeInterval(2 * 86_400)).isEmpty)
    }
}
