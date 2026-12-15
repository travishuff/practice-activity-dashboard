import PracticeKit
import SwiftUI
import WidgetKit

@main
struct PracticeWidgetBundle: WidgetBundle {
  var body: some Widget {
    PracticeWidget()
  }
}

struct PracticeWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PracticeActivity", provider: PracticeTimeline()) { entry in
      PracticeWidgetView(entry: entry)
        .containerBackground(for: .widget) { Theme.card }
    }
    .configurationDisplayName("Practice Activity")
    .description("Today's practice, your streak, and the year so far.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge,
      .accessoryRectangular, .accessoryInline, .accessoryCircular,
    ])
  }
}

struct PracticeWidgetView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PracticeEntry

  var body: some View {
    switch entry.content {
    case .notConfigured:
      NotConfiguredView(family: family)
    case .practice(let summary, let totalHours):
      switch family {
      case .systemSmall: SmallView(summary: summary)
      case .systemMedium: MediumView(summary: summary)
      case .systemLarge: LargeView(entry: entry, summary: summary, totalHours: totalHours)
      case .accessoryRectangular: RectangularView(summary: summary)
      case .accessoryCircular: CircularView(summary: summary)
      case .accessoryInline: Text(inlineText(summary))
      default: SmallView(summary: summary)
      }
    }
  }

  private func inlineText(_ summary: PracticeSummary) -> String {
    let today = summary.todayDay.map { Duration.short($0.minutes) } ?? "—"
    return "\(today) today · \(summary.currentStreak)-day streak"
  }
}

// MARK: - Pieces

private struct Stat: View {
  var label: String
  var value: String
  var emphasized = false

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(label)
        .font(.caption2.weight(.medium))
        .foregroundStyle(Theme.muted)
      Text(value)
        .font(emphasized ? .title2.weight(.bold) : .subheadline.weight(.semibold))
        .foregroundStyle(emphasized ? Theme.accent : Theme.ink)
        .minimumScaleFactor(0.7)
        .lineLimit(1)
    }
  }
}

private func todayText(_ summary: PracticeSummary) -> String {
  guard let today = summary.todayDay else { return "—" }
  return today.minutes > 0 ? Duration.short(today.minutes) : "Not yet"
}

private func streakText(_ summary: PracticeSummary) -> String {
  let streak = summary.currentStreak
  return "\(streak) \(streak == 1 ? "day" : "days")"
}

private struct StreakLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 2) {
      configuration.icon.foregroundStyle(Theme.accent)
      configuration.title.foregroundStyle(Theme.ink)
    }
  }
}

// MARK: - Families

private struct SmallView: View {
  var summary: PracticeSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        Stat(label: "Today", value: todayText(summary), emphasized: true)
        Spacer(minLength: 4)
        Label("\(summary.currentStreak)", systemImage: "flame.fill")
          .labelStyle(StreakLabelStyle())
          .font(.caption.weight(.semibold))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("Current streak \(streakText(summary))")
      }
      FittedHeatmap(summary: summary, gap: 2)
    }
  }
}

private struct MediumView: View {
  var summary: PracticeSummary

  var body: some View {
    HStack(alignment: .top, spacing: 14) {
      VStack(alignment: .leading, spacing: 7) {
        Stat(label: "Today", value: todayText(summary), emphasized: true)
        Stat(label: "Average / day", value: Duration.short(summary.daily.average))
        Stat(label: "Streak", value: streakText(summary))
      }
      .frame(width: 96, alignment: .leading)
      FittedHeatmap(summary: summary, gap: 2.5)
    }
  }
}

private struct LargeView: View {
  var entry: PracticeEntry
  var summary: PracticeSummary
  var totalHours: Double

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        Text(Titles.app(entry.userName))
          .font(.headline)
          .foregroundStyle(Theme.ink)
          .lineLimit(1)
        Spacer()
        Text("Day \(summary.elapsedDays) of \(practicePeriodDays)")
          .font(.caption.weight(.medium))
          .foregroundStyle(Theme.muted)
      }

      GeometryReader { proxy in
        let weeks = ActivityGrid.period(summary)
        let gap: CGFloat = 1.5
        let cell = (proxy.size.width - gap * CGFloat(weeks.count - 1)) / CGFloat(weeks.count)
        HeatmapView(weeks: weeks, cell: cell, gap: gap, showMonths: true)
      }
      // Tall enough for the widest large widget (about 5.4 pt cells).
      .frame(height: 64, alignment: .top)

      SplitBar(summary: summary)

      Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
        GridRow {
          Stat(label: "Today", value: todayText(summary), emphasized: true)
          Stat(label: "Total", value: Duration.short(totalHours * 60), emphasized: true)
        }
        GridRow {
          Stat(label: "Average / day", value: Duration.short(summary.daily.average))
          Stat(label: "Streak", value: streakText(summary))
        }
        GridRow {
          Stat(label: "Longest day", value: Duration.short(summary.daily.maximum))
          Stat(label: "Longest streak", value: Titles.days(summary.streaks.maximum))
        }
      }

      if let staleSince = entry.staleSince {
        Text(Titles.refreshed(staleSince, live: false))
          .font(.caption2)
          .foregroundStyle(Theme.muted)
      }
    }
  }
}

private struct RectangularView: View {
  var summary: PracticeSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text("Today \(todayText(summary))")
        .font(.headline)
        .widgetAccentable()
      Text("Avg \(Duration.short(summary.daily.average)) · \(streakText(summary))")
        .font(.caption)
      Text("\(summary.practiceDays) of \(summary.elapsedDays) days practiced")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct CircularView: View {
  var summary: PracticeSummary

  var body: some View {
    let fraction = summary.elapsedDays > 0 ? Double(summary.practiceDays) / Double(summary.elapsedDays) : 0
    Gauge(value: fraction) {
      Text("Days")
    } currentValueLabel: {
      Text("\(summary.currentStreak)")
    }
    .gaugeStyle(.accessoryCircularCapacity)
    .widgetAccentable()
    .accessibilityLabel("\(summary.currentStreak)-day streak, \(Int((fraction * 100).rounded()))% of days practiced")
  }
}

private struct NotConfiguredView: View {
  var family: WidgetFamily

  var body: some View {
    switch family {
    case .accessoryInline:
      Text("Open Practice Activity to connect")
    case .accessoryRectangular, .accessoryCircular:
      Text("Connect a Practice Log").font(.caption)
    default:
      VStack(alignment: .leading, spacing: 6) {
        Text("Practice Activity")
          .font(.headline)
          .foregroundStyle(Theme.ink)
        Text("Open the app to connect your Practice Log.")
          .font(.caption)
          .foregroundStyle(Theme.muted)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }
}

#Preview(as: .systemMedium) {
  PracticeWidget()
} timeline: {
  PracticeEntry(date: .now, content: PracticeTimeline.sample(), userName: nil)
}
