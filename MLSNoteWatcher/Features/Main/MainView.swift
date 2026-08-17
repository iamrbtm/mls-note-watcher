import SwiftUI

struct MainView: View {
    @Environment(\.openSettings) private var openSettings
    @StateObject private var viewModel = MainViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    statusRow(
                        title: "Apify token",
                        value: apifyStatusText,
                        isReady: viewModel.apifyReady
                    )
                    statusRow(
                        title: "Apple Notes",
                        value: viewModel.notesReady ? "Ready" : "Needs check",
                        isReady: viewModel.notesReady
                    )
                    statusRow(
                        title: "Notes formatting",
                        value: viewModel.notesFormattingReady ? "Write enabled" : "Verification required",
                        isReady: viewModel.notesFormattingReady
                    )
                    statusRow(
                        title: "Formatting confirmation",
                        value: viewModel.notesFormattingConfirmed ? "Confirmed" : "Required",
                        isReady: viewModel.notesFormattingConfirmed
                    )
                    Divider()
                    HStack(spacing: 24) {
                        metric(title: "Waiting", value: viewModel.newMLSCount)
                        metric(title: "Saved", value: viewModel.housesMLSCount)
                    }
                    Toggle(
                        isOn: Binding(
                            get: { viewModel.notesFormattingConfirmed },
                            set: { viewModel.setNotesFormattingConfirmed($0) }
                        )
                    ) {
                        Label("Validation note checked", systemImage: "checklist.checked")
                    }
                    .disabled(viewModel.isWorking)
                }
                .padding(.vertical, 4)
            }

            Text(viewModel.statusMessage)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = viewModel.lastSummary {
                GroupBox("Last run") {
                    HStack(spacing: 20) {
                        metric(title: "Added", value: summary.added)
                        metric(title: "Existing", value: summary.existing)
                        metric(title: "Unresolved", value: summary.unresolved)
                        metric(title: "Failed", value: summary.failed)
                    }
                    .padding(.vertical, 4)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button {
                        Task { await viewModel.checkSetup() }
                    } label: {
                        Label("Check Setup", systemImage: "checkmark.shield")
                    }
                    .disabled(viewModel.isWorking)

                    Button {
                        Task { await viewModel.writeValidationNote() }
                    } label: {
                        Label("Write Validation Note", systemImage: "checklist")
                    }
                    .disabled(viewModel.isWorking || !viewModel.notesFormattingReady)

                    Spacer()

                    Button {
                        openSettings()
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }

                Button {
                    Task { await viewModel.processNewHouses() }
                } label: {
                    Label("Process New Houses", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canProcess)
            }

            if viewModel.isWorking {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(24)
        .frame(width: 520)
        .task {
            await viewModel.checkSetup()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image("Logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("MLS Note Watcher")
                    .font(.title2)
                    .fontWeight(.semibold)
                Text("Moves new Realtracs matches from Notes into Houses we like.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var apifyStatusText: String {
        if viewModel.apifyReady {
            return "Connected"
        }

        return viewModel.hasToken ? "Needs test" : "Required"
    }

    private func statusRow(title: String, value: String, isReady: Bool) -> some View {
        HStack {
            Image(systemName: isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isReady ? .green : .orange)
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }

    private func metric(title: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.formatted())
                .font(.title3.monospacedDigit())
                .fontWeight(.semibold)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 72, alignment: .leading)
    }
}
