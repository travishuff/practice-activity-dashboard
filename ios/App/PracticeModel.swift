import Observation
import PracticeKit
import SwiftUI
import WidgetKit

@MainActor
@Observable
final class PracticeModel {
  private let store = PracticeStore.shared

  private(set) var sheetURL: String?
  private(set) var userName: String?
  private(set) var payload: PracticePayload?
  /// False when the payload on screen came from the cache after a failed fetch.
  private(set) var live = false
  private(set) var isRefreshing = false
  private(set) var errorMessage: String?
  /// State rather than a read at render time, so the view updates at midnight.
  private(set) var today = CalendarDay.localKey()

  init() {
    sheetURL = store.sheetURL
    userName = store.userName
    if let sheetURL { payload = store.cachedPayload(for: sheetURL) }
  }

  var summary: PracticeSummary? { payload?.summary(today: today) }

  func rollOverToday() {
    today = CalendarDay.localKey()
  }

  /// Validates the sheet by reading it, and saves it only if that worked.
  func connect(sheetURL: String, userName: String) async -> Bool {
    errorMessage = nil
    isRefreshing = true
    defer { isRefreshing = false }

    let url = sheetURL.trimmingCharacters(in: .whitespacesAndNewlines)
    do {
      let fresh = try await PracticeClient.fetch(sheetURL: url)
      store.sheetURL = url
      store.userName = userName.trimmingCharacters(in: .whitespacesAndNewlines)
      store.save(fresh, for: url)
      self.sheetURL = url
      self.userName = store.userName
      payload = fresh
      live = true
      WidgetCenter.shared.reloadAllTimelines()
      return true
    } catch {
      errorMessage = Self.message(error)
      return false
    }
  }

  func refresh() async {
    guard let sheetURL, !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    rollOverToday()

    do {
      let fresh = try await PracticeClient.fetch(sheetURL: sheetURL)
      store.save(fresh, for: sheetURL)
      payload = fresh
      live = true
      errorMessage = nil
      WidgetCenter.shared.reloadAllTimelines()
    } catch {
      live = false
      errorMessage = Self.message(error)
    }
  }

  func disconnect() {
    store.clear()
    sheetURL = nil
    userName = nil
    payload = nil
    live = false
    errorMessage = nil
    WidgetCenter.shared.reloadAllTimelines()
  }

  private static func message(_ error: Error) -> String {
    (error as? PracticeSheetError)?.message ?? "Practice Activity could not read the Practice Log. Try again."
  }
}
