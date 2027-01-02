import Foundation

/// Length of a Practice Log period, in days. Mirrors PRACTICE_PERIOD_DAYS in
/// app/practice-data.ts: it bounds both the window and the valid day number.
public let practicePeriodDays = 365

public struct PracticeDay: Codable, Equatable, Sendable {
  public var date: String
  public var minutes: Double
  public var items: [String]

  public init(date: String, minutes: Double, items: [String] = []) {
    self.date = date
    self.minutes = minutes
    self.items = items
  }
}

public struct PracticeSheetError: Error, Equatable, Sendable, LocalizedError {
  public enum Code: String, Codable, Sendable {
    case invalidSource = "invalid_source"
    case sourceUnavailable = "source_unavailable"
  }

  public let code: Code
  public let message: String

  public init(_ code: Code, _ message: String) {
    self.code = code
    self.message = message
  }

  public var errorDescription: String? { message }
}

/// One GViz cell: `v` is the raw value, `f` the value as the sheet displays it.
public struct SheetCell: Decodable, Equatable, Sendable {
  public enum Value: Decodable, Equatable, Sendable {
    case number(Double)
    case string(String)
    case bool(Bool)

    public init(from decoder: Decoder) throws {
      let container = try decoder.singleValueContainer()
      if let string = try? container.decode(String.self) {
        self = .string(string)
      } else if let bool = try? container.decode(Bool.self) {
        self = .bool(bool)
      } else {
        self = .number(try container.decode(Double.self))
      }
    }
  }

  public var v: Value?
  public var f: String?

  public init(v: Value? = nil, f: String? = nil) {
    self.v = v
    self.f = f
  }
}

public struct SheetRow: Decodable, Equatable, Sendable {
  public var c: [SheetCell?]?

  public init(_ cells: [SheetCell?]) {
    c = cells
  }

  func cell(_ index: Int) -> SheetCell? {
    guard let cells = c, index < cells.count else { return nil }
    return cells[index]
  }
}

public struct ParsedPracticeLog: Equatable, Sendable {
  public var data: [PracticeDay]
  public var warnings: [String]
  /// Day 1 of the Practice Log, derived from the sheet's own day numbering.
  public var periodStart: String
}

/// Port of app/practice-sheet.ts. The rules are documented in AGENTS.md under
/// "Parser rules"; keep the two implementations in step.
public enum PracticeSheet {
  /// JavaScript's `Number(raw)`, restricted to finite results.
  static func cellNumber(_ cell: SheetCell?) -> Double? {
    switch cell?.v {
    case nil: return nil
    case .number(let value): return value.isFinite ? value : nil
    case .bool(let value): return value ? 1 : 0
    case .string(let raw):
      if raw.isEmpty { return nil }
      let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty { return 0 }
      guard let value = Double(trimmed), value.isFinite else { return nil }
      return value
    }
  }

  /// The single definition of a day-header row. The header scan and the item
  /// loop must share it: when they disagreed, a stray number in column A ended
  /// a day early and silently discarded every item row after it.
  static func isDayNumber(_ value: Double) -> Bool {
    value.rounded() == value && value >= 1 && value <= Double(practicePeriodDays)
  }

  static func cellText(_ cell: SheetCell?) -> String? {
    let raw: String?
    if let formatted = cell?.f {
      raw = formatted
    } else if case .string(let value)? = cell?.v {
      raw = value
    } else {
      raw = nil
    }
    guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
      return nil
    }
    return text
  }

  static func parseDate(_ cell: SheetCell?) -> String? {
    if case .string(let raw)? = cell?.v,
       let match = raw.wholeMatch(of: /Date\((\d+),(\d+),(\d+)\)/),
       let year = Int(match.1), let month = Int(match.2), let day = Int(match.3) {
      return CalendarDay.key(year: year, month: month + 1, day: day)
    }

    guard let displayed = cell?.f,
          let match = displayed.wholeMatch(of: /(\d{1,2})[-\/](\d{1,2})[-\/](\d{2,4})/),
          let month = Int(match.1), let day = Int(match.2), let rawYear = Int(match.3)
    else { return nil }
    let year = rawYear < 100 ? 2000 + rawYear : rawYear
    return CalendarDay.key(year: year, month: month, day: day)
  }

  /// How JavaScript prints a number in a template string, for warnings that
  /// match the desktop app's word for word.
  static func jsNumber(_ value: Double) -> String {
    if value.rounded() == value, abs(value) < 1e15 { return String(Int(value)) }
    return String(value)
  }

  private struct Envelope: Decodable {
    struct Table: Decodable { var rows: [SheetRow] }
    var table: Table
  }

  public static func parseGvizRows(_ text: String) throws -> [SheetRow] {
    guard let start = text.firstIndex(of: "{"),
          let end = text.lastIndex(of: "}"),
          start < end
    else {
      throw PracticeSheetError(.invalidSource, "Google Sheets returned an invalid response")
    }
    do {
      return try JSONDecoder().decode(Envelope.self, from: Data(text[start...end].utf8)).table.rows
    } catch {
      throw PracticeSheetError(.invalidSource, "Google Sheets returned an invalid response")
    }
  }

  public static func parsePracticeDays(_ rows: [SheetRow]) throws -> ParsedPracticeLog {
    struct Header {
      var index: Int
      var day: Int
      var date: String?
      var rawDate: String?
    }

    let headers: [Header] = rows.enumerated().compactMap { index, row in
      guard let day = cellNumber(row.cell(0)), isDayNumber(day) else { return nil }
      return Header(index: index, day: Int(day), date: parseDate(row.cell(1)), rawDate: cellText(row.cell(1)))
    }

    guard let anchor = headers.first(where: { $0.date != nil }),
          let anchorOrdinal = anchor.date.flatMap(CalendarDay.ordinal)
    else {
      throw PracticeSheetError(.invalidSource, "No dated practice days were found")
    }

    let periodStart = anchorOrdinal - (anchor.day - 1)
    var seenDays = Set<Int>()
    var seenDates = Set<String>()
    var data: [PracticeDay] = []
    var warnings: [String] = []

    for header in headers {
      if !seenDays.insert(header.day).inserted {
        throw PracticeSheetError(.invalidSource, "Day \(header.day) appears more than once")
      }
      if header.rawDate != nil && header.date == nil {
        throw PracticeSheetError(.invalidSource, "Day \(header.day) has an invalid date")
      }

      var minutes = 0.0
      var items: [String] = []
      var index = header.index + 1
      while index < rows.count {
        defer { index += 1 }
        if let dayColumn = cellNumber(rows[index].cell(0)) {
          if isDayNumber(dayColumn) { break }
          // A totals row, a section marker, or a typo. Skipping it keeps the
          // day's remaining item rows attached to the day, and counting its
          // column-E value would inflate the day instead.
          warnings.append("Day \(header.day): ignored a row whose day column reads \(jsNumber(dayColumn))")
          continue
        }
        guard let value = cellNumber(rows[index].cell(4)) else { continue }
        if value < 0 {
          throw PracticeSheetError(.invalidSource, "Day \(header.day) contains negative practice time")
        }
        minutes += value
        if value > 0, let item = cellText(rows[index].cell(2)), !items.contains(item) {
          items.append(item)
        }
      }

      let expectedDate = CalendarDay.key(ordinal: periodStart + header.day - 1)
      if let date = header.date, date != expectedDate {
        throw PracticeSheetError(.invalidSource, "Day \(header.day) does not match its calendar date")
      }

      // A blank column-B cell with no practice remains a future day. If
      // minutes exist, keep the entry and say which date was inferred.
      if header.date == nil && minutes == 0 { continue }
      let resolvedDate = header.date ?? expectedDate
      if header.date == nil {
        warnings.append("Day \(header.day) has practice time but no date; using \(resolvedDate)")
      }
      if !seenDates.insert(resolvedDate).inserted {
        throw PracticeSheetError(.invalidSource, "Date \(resolvedDate) appears more than once")
      }
      data.append(PracticeDay(date: resolvedDate, minutes: minutes, items: items))
    }

    // Identical anomalies repeated down a column would otherwise flood the UI.
    var seenWarnings = Set<String>()
    return ParsedPracticeLog(
      data: data,
      warnings: warnings.filter { seenWarnings.insert($0).inserted },
      periodStart: CalendarDay.key(ordinal: periodStart)
    )
  }

  public static func totalHours(_ data: [PracticeDay]) -> Double {
    data.reduce(0) { $0 + $1.minutes } / 60
  }

  private static func sheetParts(of sheetURL: String) throws -> (id: String, gid: String) {
    guard let url = URLComponents(string: sheetURL.trimmingCharacters(in: .whitespacesAndNewlines)),
          url.scheme == "https" || url.scheme == "http"
    else {
      throw PracticeSheetError(.invalidSource, "Enter a valid Google Sheets sharing URL")
    }

    let id = url.path.wholeMatch(of: /\/spreadsheets\/d\/([^\/]+)(\/.*)?/).map { String($0.1) }
    guard url.host?.lowercased() == "docs.google.com", let id else {
      throw PracticeSheetError(.invalidSource, "The URL must be a Google Sheets sharing URL")
    }

    let hashGid = URLComponents(string: "?" + (url.fragment ?? ""))?
      .queryItems?.first { $0.name == "gid" }?.value
    let gid = url.queryItems?.first { $0.name == "gid" }?.value ?? hashGid ?? "0"
    return (id, gid)
  }

  public static func dataFeedURL(for sheetURL: String) throws -> URL {
    let (id, gid) = try sheetParts(of: sheetURL)
    var feed = URLComponents()
    feed.scheme = "https"
    feed.host = "docs.google.com"
    feed.path = "/spreadsheets/d/\(id)/gviz/tq"
    feed.queryItems = [
      URLQueryItem(name: "tqx", value: "out:json"),
      URLQueryItem(name: "gid", value: gid),
      URLQueryItem(name: "range", value: "A:E"),
    ]
    guard let result = feed.url else {
      throw PracticeSheetError(.invalidSource, "Enter a valid Google Sheets sharing URL")
    }
    return result
  }

  /// The Practice Log's tab in Google Sheets, rebuilt from its parts rather
  /// than opened as saved, so only a docs.google.com https URL is opened.
  /// Port of `buildSheetViewUrl`.
  public static func viewURL(for sheetURL: String, rows: ClosedRange<Int>? = nil) throws -> URL {
    let (id, gid) = try sheetParts(of: sheetURL)
    var view = URLComponents()
    view.scheme = "https"
    view.host = "docs.google.com"
    view.path = "/spreadsheets/d/\(id)/edit"
    let range = rows.map { "&range=A\($0.lowerBound):E\($0.upperBound)" } ?? ""
    view.fragment = "gid=\(gid)\(range)"
    guard let result = view.url else {
      throw PracticeSheetError(.invalidSource, "Enter a valid Google Sheets sharing URL")
    }
    return result
  }

  public static func exportURL(for sheetURL: String) throws -> URL {
    let (id, gid) = try sheetParts(of: sheetURL)
    var export = URLComponents()
    export.scheme = "https"
    export.host = "docs.google.com"
    export.path = "/spreadsheets/d/\(id)/export"
    export.queryItems = [
      URLQueryItem(name: "format", value: "csv"),
      URLQueryItem(name: "gid", value: gid),
    ]
    guard let result = export.url else {
      throw PracticeSheetError(.invalidSource, "Enter a valid Google Sheets sharing URL")
    }
    return result
  }

  /// Splits CSV into rows of cells. A quoted cell may hold commas and newlines.
  static func parseCsvRows(_ text: String) -> [[String]] {
    var rows: [[String]] = []
    var row: [String] = []
    var value = String.UnicodeScalarView()
    var quoted = false
    // Scalars, not Characters: Swift reads "\r\n" as a single Character.
    var scalars = text.unicodeScalars.makeIterator()
    var pending = scalars.next()

    while let scalar = pending {
      pending = scalars.next()
      if quoted {
        if scalar != "\"" {
          value.append(scalar)
        } else if pending == "\"" {
          value.append(scalar)
          pending = scalars.next()
        } else {
          quoted = false
        }
        continue
      }
      switch scalar {
      case "\"": quoted = true
      case ",":
        row.append(String(value))
        value = .init()
      case "\n":
        rows.append(row + [String(value)])
        row = []
        value = .init()
      case "\r": break
      default: value.append(scalar)
      }
    }

    if !value.isEmpty || !row.isEmpty { rows.append(row + [String(value)]) }
    return rows
  }

  /// The rows of the latest day with practice time: its header row through its
  /// last row with minutes. Port of `findLatestEntryRows`, which explains why
  /// it reads the CSV export rather than the GViz feed.
  public static func latestEntryRows(_ csv: String) -> ClosedRange<Int>? {
    var header: (day: Int, row: Int)?
    var latest: (day: Int, rows: ClosedRange<Int>)?

    for (index, cells) in parseCsvRows(csv).enumerated() {
      let column = { (position: Int) in
        cellNumber(position < cells.count ? SheetCell(v: .string(cells[position])) : nil)
      }
      if let dayColumn = column(0) {
        if isDayNumber(dayColumn) { header = (Int(dayColumn), index + 1) }
        continue
      }
      guard let header, let minutes = column(4), minutes > 0 else { continue }
      if latest.map({ header.day >= $0.day }) ?? true {
        latest = (header.day, header.row...(index + 1))
      }
    }

    return latest?.rows
  }
}
