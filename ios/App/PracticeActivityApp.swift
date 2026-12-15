import PracticeKit
import SwiftUI

@main
struct PracticeActivityApp: App {
  @State private var model = PracticeModel()
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      Group {
        if model.sheetURL == nil {
          SetupView(model: model)
        } else {
          DashboardView(model: model)
        }
      }
      .tint(Theme.accent)
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        model.rollOverToday()
        Task { await model.refresh() }
      }
      .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
        // Fires at local midnight and on time zone or clock changes.
        model.rollOverToday()
      }
    }
  }
}
