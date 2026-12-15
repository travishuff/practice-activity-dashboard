import Foundation

public struct SummaryDay: Equatable, Sendable {
  public var date: String
  public var minutes: Double
  public var items: [String]
  public var elapsed: Bool
}

public struct RangeStats: Equatable, Sendable {
  public var minimum: Double
  public var average: Double
  public var maximum: Double
}

public struct PracticeSummary: Equatable, Sendable {
  public var days: [SummaryDay]
  public var periodStart: String
  public var today: String
  public var elapsedDays: Int
  public var practiceDays: Int
  public var daysOff: Int
  public var remainingDays: Int
  public var daily: RangeStats
  public var streaks: RangeStats

  /// Sum of minutes over elapsed days.
  public var elapsedMinutes: Double {
    days.reduce(0) { $1.elapsed ? $0 + $1.minutes : $0 }
  }

  /// Today's row, or nil when today is outside the period.
  public var todayDay: SummaryDay? {
    days.first { $0.date == today }
  }

  /// Consecutive practiced days ending today, or ending yesterday when today
  /// has no practice yet, so the streak does not read 0 every morning.
  public var currentStreak: Int {
    let elapsed = days.prefix(elapsedDays)
    var streak = 0
    for (offset, day) in elapsed.reversed().enumerated() {
      if day.minutes > 0 {
        streak += 1
      } else if offset == 0 && day.date == today {
        continue
      } else {
        break
      }
    }
    return streak
  }
}

/// Port of `summarizePracticePeriod` in app/practice-metrics.ts. The formulas
/// are the canonical ones in AGENTS.md; keep the two implementations in step.
public enum PracticeMetrics {
  public static func summarize(
    _ data: [PracticeDay],
    periodStart: String?,
    today: String = CalendarDay.localKey(),
    windowDays: Int = practicePeriodDays
  ) -> PracticeSummary {
    let dayByDate = Dictionary(data.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
    // Prefer the period start implied by the sheet's day numbering. Payloads
    // cached before that field existed fall back to the earliest recorded day.
    let start = periodStart ?? dayByDate.keys.sorted().first ?? today
    let startOrdinal = CalendarDay.ordinal(start) ?? 0

    // Day 1 is elapsed and today is inside the range, hence the +1.
    let elapsedDays = min(max(CalendarDay.daysBetween(start, today) + 1, 0), windowDays)

    let days = (0..<windowDays).map { index in
      let date = CalendarDay.key(ordinal: startOrdinal + index)
      let day = dayByDate[date]
      return SummaryDay(
        date: date,
        minutes: day?.minutes ?? 0,
        items: day?.items ?? [],
        elapsed: index < elapsedDays
      )
    }

    let elapsed = days.prefix(elapsedDays)
    let practiceMinutes = elapsed.map(\.minutes).filter { $0 > 0 }
    let practiceDays = practiceMinutes.count

    var streakLengths: [Double] = []
    var currentStreak = 0
    for day in elapsed {
      if day.minutes > 0 {
        currentStreak += 1
      } else if currentStreak > 0 {
        streakLengths.append(Double(currentStreak))
        currentStreak = 0
      }
    }
    if currentStreak > 0 { streakLengths.append(Double(currentStreak)) }

    return PracticeSummary(
      days: days,
      periodStart: start,
      today: today,
      elapsedDays: elapsedDays,
      practiceDays: practiceDays,
      // Derived, so practiceDays + daysOff + remainingDays == windowDays.
      daysOff: elapsedDays - practiceDays,
      remainingDays: windowDays - elapsedDays,
      daily: RangeStats(
        // Practice days only; the average spans every elapsed day on purpose.
        minimum: practiceMinutes.min() ?? 0,
        average: average(elapsed.map(\.minutes)),
        maximum: practiceMinutes.max() ?? 0
      ),
      streaks: RangeStats(
        minimum: streakLengths.min() ?? 0,
        average: average(streakLengths),
        maximum: streakLengths.max() ?? 0
      )
    )
  }

  /// Mirrors `practiceLevel` in app/activity-view.ts.
  public static func level(minutes: Double) -> Int {
    switch minutes {
    case ...0: 0
    case ..<60: 1
    case ..<120: 2
    case ..<180: 3
    default: 4
    }
  }

  private static func average(_ values: [Double]) -> Double {
    values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
  }
}
