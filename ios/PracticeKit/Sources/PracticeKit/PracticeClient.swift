import Foundation

/// What a fetch produced: the parsed Practice Log and when it was read.
public struct PracticePayload: Codable, Equatable, Sendable {
  public var data: [PracticeDay]
  /// Day 1 of the Practice Log, derived from the sheet's own day numbering.
  public var periodStart: String?
  public var warnings: [String]
  public var checkedAt: Date

  public init(data: [PracticeDay], periodStart: String?, warnings: [String], checkedAt: Date) {
    self.data = data
    self.periodStart = periodStart
    self.warnings = warnings
    self.checkedAt = checkedAt
  }

  public var totalHours: Double { PracticeSheet.totalHours(data) }

  public func summary(today: String = CalendarDay.localKey()) -> PracticeSummary {
    PracticeMetrics.summarize(data, periodStart: periodStart, today: today)
  }
}

/// Port of `fetchPracticePayload` in app/practice-sheet.ts.
public enum PracticeClient {
  /// Where "Go to Practice Log" leads: the latest filled-in day, or the top of
  /// the tab when the sheet cannot be read or has no practice yet. Nil only for
  /// a link that is not a Google Sheets URL.
  public static func latestEntryViewURL(
    sheetURL: String,
    session: URLSession = .shared,
    timeout: TimeInterval = 5
  ) async -> URL? {
    var rows: ClosedRange<Int>?
    if let exportURL = try? PracticeSheet.exportURL(for: sheetURL) {
      let request = URLRequest(url: exportURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
      if let (body, response) = try? await session.data(for: request),
         (response as? HTTPURLResponse)?.statusCode == 200 {
        rows = PracticeSheet.latestEntryRows(String(decoding: body, as: UTF8.self))
      }
    }
    return try? PracticeSheet.viewURL(for: sheetURL, rows: rows)
  }

  public static func fetch(
    sheetURL: String,
    session: URLSession = .shared,
    timeout: TimeInterval = 10
  ) async throws -> PracticePayload {
    let feedURL = try PracticeSheet.dataFeedURL(for: sheetURL)
    var request = URLRequest(url: feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
    request.setValue("PracticeActivityDashboard/1.0", forHTTPHeaderField: "User-Agent")

    let notShared = PracticeSheetError(
      .sourceUnavailable,
      "The Practice Log is not shared as Anyone with the link · Viewer"
    )
    let unavailable = PracticeSheetError(.sourceUnavailable, "The live sheet is temporarily unavailable")

    let body: Data
    let response: URLResponse
    do {
      (body, response) = try await session.data(for: request)
    } catch {
      throw unavailable
    }

    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
      throw [401, 403, 404].contains(http.statusCode) ? notShared : unavailable
    }
    // A sheet that is not shared publicly answers with Google's sign-in page,
    // sometimes after a redirect that ends in a 200.
    if response.url?.host?.contains("accounts.google.com") == true { throw notShared }

    let text = String(decoding: body, as: UTF8.self)
    if text.contains("accounts.google.com") || text.contains("ServiceLogin") { throw notShared }

    let parsed = try PracticeSheet.parsePracticeDays(PracticeSheet.parseGvizRows(text))
    return PracticePayload(
      data: parsed.data,
      periodStart: parsed.periodStart,
      warnings: parsed.warnings,
      checkedAt: .now
    )
  }
}
