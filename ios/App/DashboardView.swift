import PracticeKit
import SwiftUI

struct DashboardView: View {
  var model: PracticeModel

  @Environment(\.openURL) private var openURL

  @State private var selectedDate: String?
  @State private var isChangingSheet = false

  var body: some View {
    NavigationStack {
      ScrollView {
        if let payload = model.payload, let summary = model.summary {
          VStack(alignment: .leading, spacing: 16) {
            if let error = model.errorMessage {
              Label(error, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.red.opacity(0.08), in: .rect(cornerRadius: 12))
            }
            heatmapCard(summary)
            statsCards(summary, totalHours: payload.totalHours)
            footer(payload)
          }
          .padding()
        } else {
          ContentUnavailableView {
            Label("No practice data yet", systemImage: "calendar")
          } description: {
            Text(model.errorMessage ?? "Pull down to read the Practice Log.")
          }
          .padding(.top, 80)
        }
      }
      .background(Theme.paper)
      .refreshable { await model.refresh() }
      .navigationTitle(Titles.app(model.userName))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Button("Refresh", systemImage: "arrow.clockwise") {
              Task { await model.refresh() }
            }
            .disabled(model.isRefreshing)
            Button("Change Practice Log", systemImage: "tablecells") { isChangingSheet = true }
            if let sheetURL = model.sheetURL {
              Button("Go to Practice Log", systemImage: "arrow.up.forward.square") {
                Task {
                  if let url = await PracticeClient.latestEntryViewURL(sheetURL: sheetURL) { openURL(url) }
                }
              }
            }
            Button("Disconnect", systemImage: "xmark.circle", role: .destructive) { model.disconnect() }
          } label: {
            if model.isRefreshing { ProgressView() } else { Image(systemName: "ellipsis.circle") }
          }
          .accessibilityLabel("Options")
        }
      }
      .sheet(isPresented: $isChangingSheet) {
        SetupView(model: model) { isChangingSheet = false }
      }
    }
  }

  private func heatmapCard(_ summary: PracticeSummary) -> some View {
    let weeks = ActivityGrid.period(summary)
    let selected = selectedDate.flatMap { date in summary.days.first { $0.date == date } }

    return VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline) {
        Text("Daily practice").font(.headline)
        Spacer()
        Text("Day \(summary.elapsedDays) of \(practicePeriodDays)")
          .font(.caption)
          .foregroundStyle(Theme.muted)
      }

      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          HeatmapView(weeks: weeks, cell: 13, gap: 3, showMonths: true, selectedDate: selectedDate) { cell in
            selectedDate = cell.date == selectedDate ? nil : cell.date
          }
          .padding(.vertical, 2)
        }
        .onAppear {
          if let week = weeks.first(where: { $0.cells.contains { $0.isToday } }) {
            reader.scrollTo(week.id, anchor: .center)
          }
        }
      }

      HStack(alignment: .top) {
        if let selected {
          VStack(alignment: .leading, spacing: 2) {
            Text(Titles.date(selected.date, style: .dateTime.weekday(.wide).month(.wide).day().year()))
              .font(.subheadline.weight(.semibold))
            Text(!selected.elapsed ? "Not occurred yet" : selected.minutes > 0 ? Duration.text(selected.minutes) : "No practice recorded")
              .font(.subheadline)
              .foregroundStyle(Theme.accent)
            if !selected.items.isEmpty {
              Text(selected.items.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(Theme.muted)
            }
          }
        } else {
          Text("Tap a day to see its total")
            .font(.subheadline)
            .foregroundStyle(Theme.muted)
        }
        Spacer()
        legend
      }
    }
    .padding()
    .background(Theme.card, in: .rect(cornerRadius: 16))
  }

  private var legend: some View {
    HStack(spacing: 3) {
      Text("Less")
      ForEach(Theme.levels.indices, id: \.self) { level in
        RoundedRectangle(cornerRadius: 2).fill(Theme.levels[level]).frame(width: 10, height: 10)
      }
      Text("More")
    }
    .font(.caption2)
    .foregroundStyle(Theme.muted)
    .accessibilityHidden(true)
  }

  private func statsCards(_ summary: PracticeSummary, totalHours: Double) -> some View {
    VStack(spacing: 12) {
      HStack(spacing: 12) {
        card(title: "Today") {
          Text(summary.todayDay.map { $0.minutes > 0 ? Duration.short($0.minutes) : "Not yet" } ?? "—")
            .font(.title.weight(.bold))
            .foregroundStyle(Theme.accent)
        }
        card(title: "Total practice time") {
          Text(Duration.short(totalHours * 60))
            .font(.title.weight(.bold))
            .foregroundStyle(Theme.accent)
        }
      }

      card(title: "365-day activity") {
        SplitBar(summary: summary)
      }

      // The average spans every elapsed day, days off included; Shortest and
      // Longest span practice days only. They are different populations, so
      // they are not drawn as one min → avg → max range (see AGENTS.md).
      card(title: "Daily practice time") {
        VStack(alignment: .leading, spacing: 6) {
          HStack {
            labeled("Shortest", Duration.short(summary.daily.minimum))
            Spacer()
            labeled("Longest", Duration.short(summary.daily.maximum))
          }
          Text("Average \(Duration.text(summary.daily.average)) a day across all \(summary.elapsedDays) days so far, including days off.")
            .font(.caption)
            .foregroundStyle(Theme.muted)
        }
      }

      card(title: "Practice streaks") {
        HStack {
          labeled("Current", Titles.days(Double(summary.currentStreak)))
          Spacer()
          labeled("Average", Titles.days(summary.streaks.average))
          Spacer()
          labeled("Longest", Titles.days(summary.streaks.maximum))
        }
      }
    }
  }

  private func labeled(_ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(label).font(.caption).foregroundStyle(Theme.muted)
      Text(value).font(.headline)
    }
  }

  private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
      content()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding()
    .background(Theme.card, in: .rect(cornerRadius: 16))
  }

  private func footer(_ payload: PracticePayload) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(Titles.refreshed(payload.checkedAt, live: model.live || model.errorMessage == nil))
      ForEach(payload.warnings, id: \.self) { warning in
        Label(warning, systemImage: "exclamationmark.circle")
      }
    }
    .font(.caption)
    .foregroundStyle(Theme.muted)
  }
}
