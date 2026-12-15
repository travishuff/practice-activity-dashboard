import Foundation

/// Settings and the cached Practice Log, kept in the App Group the app and its
/// widget share. As on the desktop, the sheet is the source of truth and this
/// is only a cache.
public struct PracticeStore: Sendable {
  public static let appGroup = "group.com.practiceactivity.ios"

  private let suiteName: String?
  private let directory: URL?

  /// The shared App Group store. Falls back to the app's own storage when the
  /// group is unavailable, which only happens in an unsigned build.
  public static var shared: PracticeStore {
    PracticeStore(
      suiteName: appGroup,
      directory: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    )
  }

  public init(suiteName: String?, directory: URL?) {
    self.suiteName = suiteName
    self.directory = directory
  }

  private var defaults: UserDefaults {
    suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
  }

  private var cacheFile: URL {
    (directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0])
      .appendingPathComponent("practice-cache.json")
  }

  public var sheetURL: String? {
    get { defaults.string(forKey: "sheetURL") }
    nonmutating set {
      if let newValue { defaults.set(newValue, forKey: "sheetURL") } else { defaults.removeObject(forKey: "sheetURL") }
    }
  }

  public var userName: String? {
    get { defaults.string(forKey: "userName") }
    nonmutating set {
      if let newValue, !newValue.isEmpty {
        defaults.set(newValue, forKey: "userName")
      } else {
        defaults.removeObject(forKey: "userName")
      }
    }
  }

  private struct Cache: Codable {
    var sheetURL: String
    var payload: PracticePayload
  }

  /// The last payload read for `sheetURL`. A cache written for a different
  /// sheet is ignored, so changing the Practice Log never shows the old one.
  public func cachedPayload(for sheetURL: String) -> PracticePayload? {
    guard let data = try? Data(contentsOf: cacheFile),
          let cache = try? JSONDecoder().decode(Cache.self, from: data),
          cache.sheetURL == sheetURL
    else { return nil }
    return cache.payload
  }

  public func save(_ payload: PracticePayload, for sheetURL: String) {
    guard let data = try? JSONEncoder().encode(Cache(sheetURL: sheetURL, payload: payload)) else { return }
    try? data.write(to: cacheFile, options: .atomic)
  }

  public func clear() {
    sheetURL = nil
    userName = nil
    try? FileManager.default.removeItem(at: cacheFile)
  }
}
