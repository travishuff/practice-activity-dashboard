import Foundation

public struct GridCell: Equatable, Sendable, Identifiable {
  public enum State: Equatable, Sendable {
    /// Inside the period and elapsed; `level` says how much was practiced.
    case elapsed
    /// Inside the period, not yet reached.
    case future
    /// Padding before day 1 or after day 365.
    case outside
  }

  public var date: String
  public var minutes: Double
  public var state: State
  public var isToday: Bool

  public var id: String { date }
  public var level: Int { state == .elapsed ? PracticeMetrics.level(minutes: minutes) : 0 }
}

/// A heatmap column is one week, Sunday at the top, as in app/activity-view.ts.
public struct GridWeek: Equatable, Sendable, Identifiable {
  public var cells: [GridCell]
  /// "Jan", "Feb"… on the first week of each month, otherwise nil.
  public var monthLabel: String?

  public var id: String { cells[0].date }
}

public enum ActivityGrid {
  /// Every week of the period, padded to whole weeks.
  public static func period(_ summary: PracticeSummary) -> [GridWeek] {
    guard let first = summary.days.first?.date, let last = summary.days.last?.date else { return [] }
    let start = CalendarDay.adding(-CalendarDay.weekday(first), to: first)
    let end = CalendarDay.adding(6 - CalendarDay.weekday(last), to: last)
    return weeks(summary, from: start, through: end)
  }

  /// The `count` weeks ending with the one that holds today. Before day 1 or
  /// after day 365, they end at the nearest edge of the period instead.
  public static func recent(_ summary: PracticeSummary, weeks count: Int) -> [GridWeek] {
    guard let first = summary.days.first?.date, let last = summary.days.last?.date, count > 0 else {
      return []
    }
    let anchor = min(max(summary.today, first), last)
    let end = CalendarDay.adding(6 - CalendarDay.weekday(anchor), to: anchor)
    let start = CalendarDay.adding(-(count * 7 - 1), to: end)
    return weeks(summary, from: start, through: end)
  }

  private static func weeks(_ summary: PracticeSummary, from start: String, through end: String) -> [GridWeek] {
    let byDate = Dictionary(summary.days.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })
    let total = CalendarDay.daysBetween(start, end) + 1
    let cells = (0..<total).map { offset -> GridCell in
      let date = CalendarDay.adding(offset, to: start)
      let day = byDate[date]
      return GridCell(
        date: date,
        minutes: day?.minutes ?? 0,
        state: day.map { $0.elapsed ? .elapsed : .future } ?? .outside,
        isToday: date == summary.today
      )
    }

    var previousMonth: String?
    return stride(from: 0, to: cells.count, by: 7).map { index in
      let week = Array(cells[index..<min(index + 7, cells.count)])
      let month = CalendarDay.shortMonth(week[0].date)
      defer { previousMonth = month }
      return GridWeek(cells: week, monthLabel: month == previousMonth ? nil : month)
    }
  }
}
