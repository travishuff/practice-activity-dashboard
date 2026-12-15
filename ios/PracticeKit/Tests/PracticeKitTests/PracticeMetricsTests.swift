import Foundation
import Testing
@testable import PracticeKit

// Ports of tests/practice-data.test.mjs, plus the iPhone-only helpers.

private let start = "2026-01-01"
private let today = "2026-01-10"
private let fixture = [
  PracticeDay(date: "2026-01-01", minutes: 60),
  PracticeDay(date: "2026-01-02", minutes: 90),
  PracticeDay(date: "2026-01-03", minutes: 0),
  PracticeDay(date: "2026-01-04", minutes: 30),
]

private func summary(_ data: [PracticeDay] = fixture, periodStart: String? = start, today: String = today) -> PracticeSummary {
  PracticeMetrics.summarize(data, periodStart: periodStart, today: today)
}

struct PracticeMetricsTests {
  @Test func dayCountsPartitionTheWindow() {
    let s = summary()
    #expect(s.elapsedDays == 10)
    #expect(s.practiceDays == 3)
    #expect(s.daysOff == 7)
    #expect(s.remainingDays == 355)
    #expect(s.practiceDays + s.daysOff + s.remainingDays == 365)
  }

  @Test func missingRowsMatchSpelledOutZeros() {
    let spelledOut = fixture + (5...10).map { PracticeDay(date: String(format: "2026-01-%02d", $0), minutes: 0) }
    #expect(summary(spelledOut) == summary())
  }

  @Test func averageSpansEveryElapsedDayAndTheRangeOnlyPracticeDays() {
    #expect(summary().daily == RangeStats(minimum: 30, average: 18, maximum: 90))
  }

  @Test func todayIsElapsedBeforeAnyPractice() {
    let s = summary(today: "2026-01-11")
    #expect(s.elapsedDays == 11)
    #expect(s.daysOff == 8)
  }

  @Test func streaks() {
    #expect(summary().streaks == RangeStats(minimum: 1, average: 1.5, maximum: 2))
  }

  @Test func clampedAtBothEnds() {
    let early = summary([], periodStart: "2026-03-01", today: "2026-02-01")
    #expect(early.elapsedDays == 0)
    #expect(early.remainingDays == 365)
    #expect(early.daily.average == 0)

    let late = summary(today: "2027-06-01")
    #expect(late.elapsedDays == 365)
    #expect(late.remainingDays == 0)
  }

  @Test func fallsBackToTheEarliestDayWithoutAPeriodStart() {
    #expect(summary(periodStart: nil).periodStart == "2026-01-01")
  }

  @Test func currentStreakDoesNotResetBeforeTodaysPractice() {
    let days = [
      PracticeDay(date: "2026-01-07", minutes: 30),
      PracticeDay(date: "2026-01-08", minutes: 30),
      PracticeDay(date: "2026-01-09", minutes: 30),
    ]
    #expect(summary(days).currentStreak == 3)
    #expect(summary(days + [PracticeDay(date: "2026-01-10", minutes: 5)]).currentStreak == 4)
    #expect(summary(days, today: "2026-01-11").currentStreak == 0)
  }

  @Test func levelsMatchTheDesktopLegend() {
    #expect([0, 1, 59, 60, 119, 120, 179, 180, 600].map { PracticeMetrics.level(minutes: $0) } == [0, 1, 1, 2, 2, 3, 3, 4, 4])
  }

  @Test func durations() {
    #expect(Duration.text(65) == "1 hour 5 minutes")
    #expect(Duration.text(120) == "2 hours")
    #expect(Duration.text(0) == "0 minutes")
    #expect(Duration.short(90.5) == "1h 31m")
    #expect(Duration.short(45) == "45m")
    #expect(Duration.short(120) == "2h")
  }
}

struct CalendarDayTests {
  @Test func roundTripsAndArithmetic() {
    #expect(CalendarDay.ordinal("1970-01-01") == 0)
    #expect(CalendarDay.key(ordinal: CalendarDay.ordinal("2028-02-29")!) == "2028-02-29")
    #expect(CalendarDay.ordinal("2026-02-29") == nil)
    #expect(CalendarDay.daysBetween("2025-12-31", "2026-03-01") == 60)
    #expect(CalendarDay.weekday("2026-12-14") == 1) // a Monday
    #expect(CalendarDay.adding(365, to: "2026-01-01") == "2027-01-01")
  }

  @Test func todayComesFromTheLocalClock() {
    // 2026-07-01 02:30 UTC is still June 30 in Los Angeles.
    let instant = Date(timeIntervalSince1970: 1_782_873_000)
    #expect(CalendarDay.localKey(instant, timeZone: TimeZone(identifier: "UTC")!) == "2026-07-01")
    #expect(CalendarDay.localKey(instant, timeZone: TimeZone(identifier: "America/Los_Angeles")!) == "2026-06-30")
  }
}

struct ActivityGridTests {
  @Test func periodIsPaddedToWholeWeeks() {
    let weeks = ActivityGrid.period(summary())
    #expect(weeks.allSatisfy { $0.cells.count == 7 })
    #expect(weeks.flatMap(\.cells).filter { $0.state != .outside }.count == 365)
    #expect(CalendarDay.weekday(weeks[0].cells[0].date) == 0)
    #expect(weeks[0].monthLabel == "Dec")
    #expect(weeks[1].monthLabel == "Jan")
  }

  @Test func recentWeeksEndWithTodaysWeek() {
    let weeks = ActivityGrid.recent(summary(), weeks: 4)
    let cells = weeks.flatMap(\.cells)
    #expect(weeks.count == 4)
    #expect(cells.contains { $0.isToday && $0.date == today })
    #expect(CalendarDay.weekday(cells.last!.date) == 6)
    #expect(cells.first { $0.date == "2026-01-02" }?.level == 2)
    #expect(cells.first { $0.date == "2025-12-31" }?.state == .outside)

    // Thursday: the rest of the week has not happened yet.
    let midweek = ActivityGrid.recent(summary(today: "2026-01-08"), weeks: 1).flatMap(\.cells)
    #expect(midweek.map(\.state) == [.elapsed, .elapsed, .elapsed, .elapsed, .elapsed, .future, .future])
  }
}
