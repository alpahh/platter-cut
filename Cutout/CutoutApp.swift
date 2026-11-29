import SwiftUI

@main
struct CutoutApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("Cutout", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 900, minHeight: 600)
                .onAppear { model.openLaunchArgument() }
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { model.openPanel() }
                    .keyboardShortcut("o")
            }
            EditCommands(model: model)
            CommandGroup(after: .toolbar) {
                Button("Zoom In") { model.zoomIn() }
                    .keyboardShortcut("=")
                Button("Zoom Out") { model.zoomOut() }
                    .keyboardShortcut("-")
                Button("Actual Size") { model.actualSize() }
                    .keyboardShortcut("0")
                Button("Zoom to Fit") { model.zoomToFit() }
                    .keyboardShortcut("9")
            }
        }

        Settings {
            SettingsView()
        }
    }
}
