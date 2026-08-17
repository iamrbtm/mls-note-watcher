import SwiftUI

struct MainView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("MLS Note Watcher")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Core implementation is being assembled.")
                .foregroundStyle(.secondary)

            Button("Process New Houses") {
            }
            .disabled(true)
        }
        .padding(24)
        .frame(width: 420)
    }
}

