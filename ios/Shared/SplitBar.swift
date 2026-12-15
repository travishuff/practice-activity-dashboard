import PracticeKit
import SwiftUI

/// Practiced, off and remaining days as one bar, as on the desktop.
struct SplitBar: View {
  var summary: PracticeSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      GeometryReader { proxy in
        let unit = proxy.size.width / CGFloat(practicePeriodDays)
        HStack(spacing: 0) {
          Theme.accent.frame(width: unit * CGFloat(summary.practiceDays))
          Theme.off.frame(width: unit * CGFloat(summary.daysOff))
          Theme.future
        }
        .clipShape(Capsule())
      }
      .frame(height: 6)
      Text("\(summary.practiceDays) practiced · \(summary.daysOff) off · \(summary.remainingDays) remaining")
        .font(.caption2)
        .foregroundStyle(Theme.muted)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(summary.practiceDays) practice days, \(summary.daysOff) days off, \(summary.remainingDays) remaining")
  }
}
