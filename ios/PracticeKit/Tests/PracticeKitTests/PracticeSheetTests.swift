import Foundation
import Testing
@testable import PracticeKit

// Ports of tests/practice-sheet.test.mjs.

private func number(_ value: Double) -> SheetCell { SheetCell(v: .number(value)) }
private func text(_ value: String) -> SheetCell { SheetCell(v: .string(value)) }
private func date(_ year: Int, _ month: Int, _ day: Int) -> SheetCell {
  SheetCell(v: .string("Date(\(year),\(month),\(day))"), f: "\(month + 1)-\(day)-\(year % 100)")
}
private func header(_ day: Double, _ dateCell: SheetCell? = nil) -> SheetRow { SheetRow([number(day), dateCell]) }
private func item(_ name: String?, _ minutes: Double?) -> SheetRow {
  SheetRow([nil, nil, name.map(text), nil, minutes.map(number)])
}
private func stray(_ day: Double, _ minutes: Double) -> SheetRow {
  SheetRow([number(day), nil, text("TOTALS"), nil, number(minutes)])
}

private let practiceRows = [
  header(1, date(2025, 8, 7)),
  item("Rudiments", 60),
  item("Grooves", 30),
  header(2, date(2025, 8, 8)),
  item("Day off", 0),
  header(3),
  item(nil, 0),
]

private func expectSheetError(_ message: String, _ rows: [SheetRow]) {
  #expect(throws: PracticeSheetError(.invalidSource, message)) {
    try PracticeSheet.parsePracticeDays(rows)
  }
}

struct PracticeSheetTests {
  @Test func gvizEnvelopeIsValidated() throws {
    let rows = try PracticeSheet.parseGvizRows(
      #"google.visualization.Query.setResponse({"table":{"rows":[{"c":[{"v":1},{"v":"Date(2025,8,7)","f":"9-7-25"}]}]}});"#
    )
    #expect(rows == [header(1, date(2025, 8, 7))])
    #expect(throws: PracticeSheetError(.invalidSource, "Google Sheets returned an invalid response")) {
      try PracticeSheet.parseGvizRows("not a Google Sheets response")
    }
  }

  @Test func blankDateWithNoPracticeRemainsAFutureDay() throws {
    let parsed = try PracticeSheet.parsePracticeDays(practiceRows)
    #expect(parsed.data == [
      PracticeDay(date: "2025-09-07", minutes: 90, items: ["Rudiments", "Grooves"]),
      PracticeDay(date: "2025-09-08", minutes: 0, items: []),
    ])
    #expect(parsed.warnings.isEmpty)
    #expect(parsed.periodStart == "2025-09-07")
  }

  @Test func undatedPracticeIsKeptWithAWarning() throws {
    var rows = practiceRows
    rows[6] = item("Future practice", 45)
    let parsed = try PracticeSheet.parsePracticeDays(rows)
    #expect(parsed.data.last == PracticeDay(date: "2025-09-09", minutes: 45, items: ["Future practice"]))
    #expect(parsed.warnings == ["Day 3 has practice time but no date; using 2025-09-09"])
  }

  @Test func strayNumberDoesNotTruncateTheDay() throws {
    let parsed = try PracticeSheet.parsePracticeDays([
      header(1, date(2025, 8, 7)),
      item("Rudiments", 60),
      stray(999, 60),
      item("Grooves", 45),
      header(2, date(2025, 8, 8)),
      item("Fills", 30),
    ])
    #expect(parsed.data == [
      PracticeDay(date: "2025-09-07", minutes: 105, items: ["Rudiments", "Grooves"]),
      PracticeDay(date: "2025-09-08", minutes: 30, items: ["Fills"]),
    ])
    #expect(parsed.warnings == ["Day 1: ignored a row whose day column reads 999"])
  }

  @Test func structuralErrorsFailClosed() {
    expectSheetError("Day 1 appears more than once", [header(1, date(2025, 8, 7)), header(1, date(2025, 8, 7))])
    expectSheetError("Day 2 does not match its calendar date", [header(1, date(2025, 8, 7)), header(2, date(2025, 8, 9))])
    expectSheetError("Day 2 has an invalid date", [header(1, date(2025, 8, 7)), header(2, date(2025, 8, 31))])
    expectSheetError("Day 1 contains negative practice time", [header(1, date(2025, 8, 7)), item("Bad entry", -15)])
    expectSheetError("No dated practice days were found", [header(1), item("X", 10)])
  }

  @Test func repeatedAnomaliesCollapse() throws {
    let parsed = try PracticeSheet.parsePracticeDays([
      header(1, date(2025, 8, 7)),
      stray(999, 10),
      item("Rudiments", 60),
      stray(999, 10),
    ])
    #expect(parsed.data[0].minutes == 60)
    #expect(parsed.warnings.count == 1)
  }

  @Test func everyParsedDateLandsInsideTheWindow() throws {
    var rows = [header(1, date(2025, 0, 1)), item("X", 60)]
    for dayColumn in [365.0, 366, 400, 0, -1, 1.5] {
      rows += [header(dayColumn), item("Y", 30)]
    }
    let parsed = try PracticeSheet.parsePracticeDays(rows)
    let offsets = parsed.data.map { CalendarDay.daysBetween(parsed.periodStart, $0.date) }
    #expect(offsets == [0, practicePeriodDays - 1])
  }

  @Test func sharingURLsBecomeFeeds() throws {
    #expect(
      try PracticeSheet.dataFeedURL(for: "https://docs.google.com/spreadsheets/d/example-sheet/edit?usp=sharing#gid=42").absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/gviz/tq?tqx=out:json&gid=42&range=A:E"
    )
    #expect(
      try PracticeSheet.dataFeedURL(for: "https://docs.google.com/spreadsheets/d/example-sheet/edit?gid=7").absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/gviz/tq?tqx=out:json&gid=7&range=A:E"
    )
    #expect(
      try PracticeSheet.dataFeedURL(for: "https://docs.google.com/spreadsheets/d/example-sheet").absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/gviz/tq?tqx=out:json&gid=0&range=A:E"
    )
    #expect(throws: PracticeSheetError(.invalidSource, "The URL must be a Google Sheets sharing URL")) {
      try PracticeSheet.dataFeedURL(for: "https://example.com/not-a-sheet")
    }
    #expect(throws: PracticeSheetError(.invalidSource, "Enter a valid Google Sheets sharing URL")) {
      try PracticeSheet.dataFeedURL(for: "not a url")
    }
  }

  @Test func sharingURLsOpenAsTheirTabInGoogleSheets() throws {
    #expect(
      try PracticeSheet.viewURL(for: "https://docs.google.com/spreadsheets/d/example-sheet/edit?usp=sharing#gid=42").absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/edit#gid=42"
    )
    #expect(
      try PracticeSheet.viewURL(for: "http://docs.google.com/spreadsheets/d/example-sheet/view").absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/edit#gid=0"
    )
    #expect(throws: PracticeSheetError(.invalidSource, "The URL must be a Google Sheets sharing URL")) {
      try PracticeSheet.viewURL(for: "https://example.com/spreadsheets/d/example-sheet")
    }
  }

  @Test func latestEntryIsTheLastDayWithPracticeTime() throws {
    let csv = [
      "Practice Log,,,,",
      #""1. Start with an ""outcome""",,,,"#,
      "Day,Date,Assignment,,Time Spent (mins):",
      "1,9-7-26,,,",
      ",1,\"Hands, feet\nand more\",FALSE,45",
      ",2,,FALSE,",
      ",,,,",
      "",
      "Day,Date,Assignment,,Time Spent (mins):",
      "2,9-8-26,,,",
      ",1,Hands,FALSE,60",
      ",2,Reading,FALSE,15",
      ",3,,FALSE,",
      "999,,TOTALS,,120",
      "Day,Date,Assignment,,Time Spent (mins):",
      "3,,,,",
      ",1,,FALSE,",
    ].joined(separator: "\r\n")
    #expect(PracticeSheet.latestEntryRows(csv) == 10...12)
    #expect(PracticeSheet.latestEntryRows("Day,Date\r\n1,,,,\r\n,1,,FALSE,") == nil)

    let sheet = "https://docs.google.com/spreadsheets/d/example-sheet/edit#gid=42"
    #expect(
      try PracticeSheet.viewURL(for: sheet, rows: 10...12).absoluteString == "\(sheet)&range=A10:E12"
    )
    #expect(
      try PracticeSheet.exportURL(for: sheet).absoluteString
        == "https://docs.google.com/spreadsheets/d/example-sheet/export?format=csv&gid=42"
    )
  }

  @Test func displayedDatesAreReadWhenTheRawValueIsMissing() {
    #expect(PracticeSheet.parseDate(SheetCell(f: "1/3/2026")) == "2026-01-03")
    #expect(PracticeSheet.parseDate(SheetCell(f: "9-7-25")) == "2025-09-07")
    #expect(PracticeSheet.parseDate(SheetCell(f: "2/30/2026")) == nil)
  }
}
