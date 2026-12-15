import PracticeKit
import SwiftUI
import UIKit

/// The desktop palette from app/globals.css, with dark variants.
enum Theme {
  static let accent = Color(hex: 0xDF6414)
  static let ink = dynamic(light: 0x202522, dark: 0xF1F3F0)
  static let muted = dynamic(light: 0x7C847F, dark: 0x9AA29D)
  static let paper = dynamic(light: 0xF4F6F2, dark: 0x161917)
  static let card = dynamic(light: 0xFFFFFF, dark: 0x202422)
  static let off = dynamic(light: 0xFDE7D7, dark: 0x4A3022)
  static let future = dynamic(light: 0xC8CECA, dark: 0x4B524D)

  /// Heatmap levels 0–4, matching .level-0 … .level-4.
  static let levels: [Color] = [
    dynamic(light: 0xE7EAE7, dark: 0x363C38),
    dynamic(light: 0xFDE2CF, dark: 0x5C3A24),
    dynamic(light: 0xF7B37F, dark: 0x9A5626),
    Color(hex: 0xEE8740),
    accent,
  ]

  static func color(for cell: GridCell) -> Color {
    switch cell.state {
    case .elapsed: levels[cell.level]
    case .future: future
    case .outside: levels[0].opacity(0.28)
    }
  }

  private static func dynamic(light: UInt32, dark: UInt32) -> Color {
    Color(UIColor { traits in
      UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
    })
  }
}

extension Color {
  init(hex: UInt32) {
    self.init(UIColor(hex: hex))
  }
}

extension UIColor {
  convenience init(hex: UInt32) {
    self.init(
      red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1
    )
  }
}

enum Titles {
  /// Mirrors `practiceActivityTitle` in app/user-name.ts.
  static func app(_ userName: String?) -> String {
    let name = userName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return name.isEmpty ? "Practice Activity" : "Practice Activity: \(name)"
  }

  static func days(_ value: Double) -> String {
    let amount = value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    return "\(amount) \(value == 1 ? "day" : "days")"
  }

  static func date(_ key: String, style: Date.FormatStyle) -> String {
    let (year, month, day) = CalendarDay.components(key)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .now
    var format = style
    format.timeZone = calendar.timeZone
    return date.formatted(format)
  }

  /// Mirrors `formatRefreshedAt` in app/refresh-status.ts.
  static func refreshed(_ checkedAt: Date, live: Bool, now: Date = .now) -> String {
    let prefix = live ? "Last refreshed" : "Last successful refresh"
    let time = checkedAt.formatted(date: .omitted, time: .shortened)
    let calendar = Calendar.current
    if calendar.isDate(checkedAt, inSameDayAs: now) { return "\(prefix) \(time)" }
    let sameYear = calendar.component(.year, from: checkedAt) == calendar.component(.year, from: now)
    let date = checkedAt.formatted(
      sameYear ? .dateTime.month(.abbreviated).day() : .dateTime.month(.abbreviated).day().year()
    )
    return "\(prefix) \(date) at \(time)"
  }
}
