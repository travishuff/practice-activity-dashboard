import PracticeKit
import WidgetKit

struct PracticeEntry: TimelineEntry {
  enum Content {
    case notConfigured
    case practice(PracticeSummary, totalHours: Double)
  }

  var date: Date
  var content: Content
  var userName: String?
  /// Set when the latest fetch failed and the entry shows cached data.
  var staleSince: Date?
}

/// Reads the Practice Log on each refresh, falls back to the cached copy when
/// offline, and rolls "today" over at local midnight without a network call.
struct PracticeTimeline: TimelineProvider {
  func placeholder(in context: Context) -> PracticeEntry {
    PracticeEntry(date: .now, content: Self.sample(), userName: nil)
  }

  func getSnapshot(in context: Context, completion: @escaping @Sendable (PracticeEntry) -> Void) {
    let store = PracticeStore.shared
    if context.isPreview || store.sheetURL == nil {
      completion(placeholder(in: context))
      return
    }
    let cached = store.sheetURL.flatMap(store.cachedPayload(for:))
    if let cached {
      completion(Self.entry(cached, at: .now, userName: store.userName))
      return
    }
    Task {
      completion(await Self.timeline().entries[0])
    }
  }

  func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<PracticeEntry>) -> Void) {
    Task {
      completion(await Self.timeline())
    }
  }

  static func timeline(now: Date = .now) async -> Timeline<PracticeEntry> {
    let store = PracticeStore.shared
    guard let sheetURL = store.sheetURL else {
      return Timeline(entries: [PracticeEntry(date: now, content: .notConfigured)], policy: .never)
    }

    var staleSince: Date?
    let payload: PracticePayload?
    do {
      let fresh = try await PracticeClient.fetch(sheetURL: sheetURL)
      store.save(fresh, for: sheetURL)
      payload = fresh
    } catch {
      payload = store.cachedPayload(for: sheetURL)
      staleSince = payload?.checkedAt
    }

    let midnight = CalendarDay.nextLocalMidnight(after: now)
    guard let payload else {
      return Timeline(entries: [PracticeEntry(date: now, content: .notConfigured)], policy: .after(midnight))
    }

    // One entry now and one at midnight, so the day rolls over on time
    // without a network call. `.atEnd` asks for nothing sooner: iOS refreshes
    // whenever its budget allows, and the app reloads the widget each time it
    // reads the sheet.
    return Timeline(
      entries: [
        entry(payload, at: now, userName: store.userName, staleSince: staleSince),
        entry(payload, at: midnight, userName: store.userName, staleSince: staleSince),
      ],
      policy: .atEnd
    )
  }

  static func entry(_ payload: PracticePayload, at date: Date, userName: String?, staleSince: Date? = nil) -> PracticeEntry {
    PracticeEntry(
      date: date,
      content: .practice(payload.summary(today: CalendarDay.localKey(date)), totalHours: payload.totalHours),
      userName: userName,
      staleSince: staleSince
    )
  }

  /// A plausible year of practice for the widget gallery and placeholders.
  static func sample(today: String = CalendarDay.localKey()) -> PracticeEntry.Content {
    let start = CalendarDay.adding(-200, to: today)
    let data = (0...200).map { offset -> PracticeDay in
      let seed = (offset * 7_919 + 13) % 97
      let minutes = seed < 18 ? 0 : Double((seed * 3) % 150 + 15)
      return PracticeDay(date: CalendarDay.adding(offset, to: start), minutes: minutes)
    }
    let summary = PracticeMetrics.summarize(data, periodStart: start, today: today)
    return .practice(summary, totalHours: PracticeSheet.totalHours(data))
  }
}
