import SwiftUI

struct SetupView: View {
  var model: PracticeModel
  var onCancel: (() -> Void)?

  @State private var sheetURL = ""
  @State private var userName = ""
  @FocusState private var focusedField: Field?

  private enum Field { case url, name }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          VStack(alignment: .leading, spacing: 8) {
            Text("Connect your Practice Log")
              .font(.title2.weight(.bold))
            Text("Practice Activity reads the Mark Walker **Practice Log** directly from Google Sheets. In Google Sheets, choose **Share**, set General access to **Anyone with the link · Viewer**, and copy the link.")
              .font(.subheadline)
              .foregroundStyle(Theme.muted)
          }
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))
        }

        Section("Practice Log link") {
          TextField("https://docs.google.com/spreadsheets/d/…", text: $sheetURL, axis: .vertical)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focusedField, equals: .url)
          PasteButton(payloadType: String.self) { strings in
            if let first = strings.first { sheetURL = first }
          }
        }

        Section {
          TextField("Your name", text: $userName)
            .textContentType(.name)
            .focused($focusedField, equals: .name)
        } header: {
          Text("Name (optional)")
        } footer: {
          Text("Shown in the title, as on the desktop app.")
        }

        if let error = model.errorMessage {
          Section {
            Label(error, systemImage: "exclamationmark.triangle.fill")
              .foregroundStyle(.red)
          }
        }

        Section {
          Button {
            focusedField = nil
            Task {
              if await model.connect(sheetURL: sheetURL, userName: userName) { onCancel?() }
            }
          } label: {
            HStack {
              Spacer()
              if model.isRefreshing { ProgressView().padding(.trailing, 6) }
              Text(model.isRefreshing ? "Connecting…" : "Connect Practice Log").bold()
              Spacer()
            }
          }
          .disabled(sheetURL.trimmingCharacters(in: .whitespaces).isEmpty || model.isRefreshing)
        }
      }
      .toolbar {
        if let onCancel {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", action: onCancel)
          }
        }
      }
      .onAppear {
        sheetURL = model.sheetURL ?? ""
        userName = model.userName ?? ""
      }
    }
  }
}
