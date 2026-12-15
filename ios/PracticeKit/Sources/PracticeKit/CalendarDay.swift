import Foundation

/// Calendar-date arithmetic on `yyyy-MM-dd` keys, mirroring app/calendar-date.ts.
///
/// Practice Log dates carry no time zone, so they are handled as plain civil
/// dates: no `Date`, no `Calendar`, no time zone. Only "today" comes from the
/// clock, through `localKey`.
public enum CalendarDay {
  /// Days since 1970-01-01 for a valid key, or nil.
  public static func ordinal(_ key: String) -> Int? {
    let parts = key.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3,
          parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
          let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
          isValid(year: year, month: month, day: day)
    else { return nil }
    return daysFromCivil(year: year, month: month, day: day)
  }

  /// The key for a day number produced by `ordinal`.
  public static func key(ordinal: Int) -> String {
    let (year, month, day) = civilFromDays(ordinal)
    return String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// The key for a civil date, or nil when it does not exist (Feb 30) or the
  /// year is below 100, matching how `Date.UTC` rejects such years in the
  /// TypeScript parser.
  public static func key(year: Int, month: Int, day: Int) -> String? {
    guard isValid(year: year, month: month, day: day) else { return nil }
    return String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// Whole calendar days from `from` to `to`; negative when `to` precedes `from`.
  public static func daysBetween(_ from: String, _ to: String) -> Int {
    (ordinal(to) ?? 0) - (ordinal(from) ?? 0)
  }

  public static func adding(_ days: Int, to key: String) -> String {
    Self.key(ordinal: (ordinal(key) ?? 0) + days)
  }

  /// 0 for Sunday through 6 for Saturday.
  public static func weekday(_ key: String) -> Int {
    // 1970-01-01 was a Thursday.
    ((ordinal(key) ?? 0) % 7 + 7 + 4) % 7
  }

  public static func components(_ key: String) -> (year: Int, month: Int, day: Int) {
    civilFromDays(ordinal(key) ?? 0)
  }

  /// Today in the viewer's own time zone. Never derive today from a UTC
  /// date: at 19:30 in Los Angeles UTC is already tomorrow, which would age
  /// the period forward a day every evening.
  public static func localKey(_ date: Date = .now, timeZone: TimeZone = .current) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
  }

  /// The next local midnight after `date`, when "today" rolls over.
  public static func nextLocalMidnight(after date: Date = .now, timeZone: TimeZone = .current) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let start = calendar.startOfDay(for: date)
    return calendar.date(byAdding: .day, value: 1, to: start) ?? date.addingTimeInterval(86_400)
  }

  static let monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

  public static func shortMonth(_ key: String) -> String {
    monthNames[components(key).month - 1]
  }

  // MARK: - Civil date arithmetic (Howard Hinnant's algorithms)

  private static func isValid(year: Int, month: Int, day: Int) -> Bool {
    guard year >= 100, (1...12).contains(month), day >= 1 else { return false }
    return day <= daysInMonth(year: year, month: month)
  }

  private static func daysInMonth(year: Int, month: Int) -> Int {
    switch month {
    case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
    case 4, 6, 9, 11: 30
    default: 31
    }
  }

  private static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
    let y = month <= 2 ? year - 1 : year
    let era = (y >= 0 ? y : y - 399) / 400
    let yoe = y - era * 400
    let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146_097 + doe - 719_468
  }

  private static func civilFromDays(_ days: Int) -> (Int, Int, Int) {
    let z = days + 719_468
    let era = (z >= 0 ? z : z - 146_096) / 146_097
    let doe = z - era * 146_097
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let day = doy - (153 * mp + 2) / 5 + 1
    let month = mp < 10 ? mp + 3 : mp - 9
    return (yoe + era * 400 + (month <= 2 ? 1 : 0), month, day)
  }
}
