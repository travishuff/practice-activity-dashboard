import PracticeKit
import SwiftUI

/// Weeks as columns, Sunday at the top, like the desktop heatmap.
struct HeatmapView: View {
  var weeks: [GridWeek]
  var cell: CGFloat
  var gap: CGFloat
  var showMonths = false
  var selectedDate: String?
  var onSelect: ((GridCell) -> Void)?

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      if showMonths {
        let labels = visibleMonthLabels
        HStack(alignment: .bottom, spacing: gap) {
          ForEach(weeks) { week in
            // Labels overflow their one-column slot, as on the desktop.
            Color.clear
              .frame(width: cell, height: monthFont * 1.25)
              .overlay(alignment: .bottomLeading) {
                if let label = labels[week.id] {
                  Text(label)
                    .font(.system(size: monthFont, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize()
                }
              }
          }
        }
      }
      HStack(alignment: .top, spacing: gap) {
        ForEach(weeks) { week in
          VStack(spacing: gap) {
            ForEach(week.cells) { day in
              square(day)
            }
          }
          .id(week.id)
        }
      }
    }
  }

  private var monthFont: CGFloat { max(8, min(11, cell * 1.6)) }

  /// Month labels that have room: a label closer to the previous one than
  /// its own width (a month starting at the very end of the first week) is
  /// dropped rather than drawn over its neighbor.
  private var visibleMonthLabels: [String: String] {
    let columnsPerLabel = Int((monthFont * 2.2 / (cell + gap)).rounded(.up))
    var shown: [String: String] = [:]
    var lastColumn = Int.min / 2
    for (column, week) in weeks.enumerated() {
      guard let label = week.monthLabel else { continue }
      if column - lastColumn < columnsPerLabel {
        // Keep the later month: it is the one that runs on to the right.
        if let previous = weeks[safe: lastColumn] { shown[previous.id] = nil }
      }
      shown[week.id] = label
      lastColumn = column
    }
    return shown
  }

  @ViewBuilder
  private func square(_ day: GridCell) -> some View {
    let shape = RoundedRectangle(cornerRadius: max(1, cell * 0.25), style: .continuous)
    let base = shape
      .fill(Theme.color(for: day))
      .frame(width: cell, height: cell)
      .overlay {
        if day.isToday || day.date == selectedDate {
          shape.strokeBorder(Theme.ink.opacity(day.date == selectedDate ? 0.9 : 0.55), lineWidth: max(1, cell * 0.12))
        }
      }

    if let onSelect, day.state != .outside {
      Button { onSelect(day) } label: { base }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.accessibilityLabel(day))
    } else {
      base.accessibilityHidden(true)
    }
  }

  static func accessibilityLabel(_ day: GridCell) -> String {
    let date = Titles.date(day.date, style: .dateTime.weekday(.wide).month(.wide).day())
    switch day.state {
    case .future: return "\(date): not occurred yet"
    case .outside: return "\(date): outside the tracking period"
    case .elapsed: return "\(date): \(day.minutes > 0 ? Duration.text(day.minutes) : "no practice")"
    }
  }
}

/// As many recent weeks as fit the space, ending with this week.
struct FittedHeatmap: View {
  var summary: PracticeSummary
  var gap: CGFloat = 2.5

  var body: some View {
    GeometryReader { proxy in
      let cell = max(3, (proxy.size.height - gap * 6) / 7)
      let columns = max(1, Int((proxy.size.width + gap) / (cell + gap)))
      HeatmapView(weeks: ActivityGrid.recent(summary, weeks: columns), cell: cell, gap: gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    }
  }
}

extension Array {
  subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
