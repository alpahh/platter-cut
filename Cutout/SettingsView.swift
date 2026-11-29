import SwiftUI

struct SettingsView: View {
    @AppStorage("advancedMode") private var advanced = false

    var body: some View {
        Form {
            Toggle("Advanced mode", isOn: $advanced)
            Text("shows the exact cutout (the card with its real background) and Save Both")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize()
    }
}
