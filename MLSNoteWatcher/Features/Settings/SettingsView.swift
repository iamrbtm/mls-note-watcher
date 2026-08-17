import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel: SettingsViewModel

    init(viewModel: SettingsViewModel = SettingsViewModel()) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    Text("Apify token")
                    Spacer()
                    Image(systemName: viewModel.hasToken ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(viewModel.hasToken ? .green : .orange)
                        .accessibilityLabel(viewModel.hasToken ? "Token stored" : "Token missing")
                }

                SecureField("Apify API token", text: $viewModel.tokenInput)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Button("Save Token") {
                        Task { await viewModel.saveToken() }
                    }
                    .disabled(viewModel.isWorking)

                    Button("Test Connection") {
                        Task { await viewModel.testConnection() }
                    }
                    .disabled(viewModel.isWorking)

                    Button("Remove Token", role: .destructive) {
                        Task { await viewModel.removeToken() }
                    }
                    .disabled(viewModel.isWorking || !viewModel.hasToken)
                }
            }

            if !viewModel.statusMessage.isEmpty {
                Text(viewModel.statusMessage)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(width: 440)
        .task {
            await viewModel.load()
        }
    }
}

