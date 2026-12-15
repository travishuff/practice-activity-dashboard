import Foundation
import Testing
@testable import PracticeKit

/// The same Practice Log fixture the TypeScript tests read, checked against
/// what the TypeScript implementation produced for it
/// (tests/fixtures/parity-expected.json). A mismatch means the two ports
/// disagree about the sheet or about the period formulas.
struct ParityTests {
  struct Expected: Decodable {
    struct Parsed: Decodable {
      var data: [PracticeDay]
      var warnings: [String]
      var periodStart: String
    }

    struct Range: Decodable {
      var minimum: Double
      var average: Double
      var maximum: Double
    }

    struct Summary: Decodable {
      var periodStart: String
      var elapsedDays: Int
      var practiceDays: Int
      var daysOff: Int
      var remainingDays: Int
      var daily: Range
      var streaks: Range
      var elapsedMinutes: [Double]
    }

    var today: String
    var parsed: Parsed
    var summary: Summary
  }

  static let fixtures = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // PracticeKitTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // PracticeKit
    .deletingLastPathComponent() // ios
    .deletingLastPathComponent() // repository root
    .appendingPathComponent("tests/fixtures")

  let text: String
  let expected: Expected

  init() throws {
    text = try String(contentsOf: Self.fixtures.appendingPathComponent("parity-sheet.gviz.txt"), encoding: .utf8)
    expected = try JSONDecoder().decode(
      Expected.self,
      from: Data(contentsOf: Self.fixtures.appendingPathComponent("parity-expected.json"))
    )
  }

  @Test func parsingMatchesTypeScript() throws {
    let parsed = try PracticeSheet.parsePracticeDays(PracticeSheet.parseGvizRows(text))
    #expect(parsed.data == expected.parsed.data)
    #expect(parsed.warnings == expected.parsed.warnings)
    #expect(parsed.periodStart == expected.parsed.periodStart)
  }

  @Test func summaryMatchesTypeScript() throws {
    let parsed = try PracticeSheet.parsePracticeDays(PracticeSheet.parseGvizRows(text))
    let summary = PracticeMetrics.summarize(parsed.data, periodStart: parsed.periodStart, today: expected.today)
    let want = expected.summary

    #expect(summary.periodStart == want.periodStart)
    #expect(summary.elapsedDays == want.elapsedDays)
    #expect(summary.practiceDays == want.practiceDays)
    #expect(summary.daysOff == want.daysOff)
    #expect(summary.remainingDays == want.remainingDays)
    #expect(summary.daily == RangeStats(minimum: want.daily.minimum, average: want.daily.average, maximum: want.daily.maximum))
    #expect(summary.streaks == RangeStats(minimum: want.streaks.minimum, average: want.streaks.average, maximum: want.streaks.maximum))
    #expect(summary.days.filter(\.elapsed).map(\.minutes) == want.elapsedMinutes)
  }
}
