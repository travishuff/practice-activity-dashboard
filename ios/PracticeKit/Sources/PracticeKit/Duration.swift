import Foundation

/// Mirrors app/duration.ts.
public enum Duration {
  /// Whole hours and leftover minutes, after rounding to the nearest minute.
  public static func parts(_ minutes: Double) -> (hours: Int, minutes: Int) {
    let rounded = Int((minutes).rounded(.toNearestOrAwayFromZero))
    return (rounded / 60, rounded % 60)
  }

  /// "1 hour 5 minutes", "2 hours", "45 minutes", "0 minutes".
  public static func text(_ minutes: Double) -> String {
    let (hours, remainder) = parts(minutes)
    var words: [String] = []
    if hours > 0 { words.append("\(hours) \(hours == 1 ? "hour" : "hours")") }
    if remainder > 0 || hours == 0 { words.append("\(remainder) \(remainder == 1 ? "minute" : "minutes")") }
    return words.joined(separator: " ")
  }

  /// "1h 5m", "2h", "45m", "0m", for widgets where space is tight.
  public static func short(_ minutes: Double) -> String {
    let (hours, remainder) = parts(minutes)
    switch (hours, remainder) {
    case (0, _): return "\(remainder)m"
    case (_, 0): return "\(hours)h"
    default: return "\(hours)h \(remainder)m"
    }
  }
}
