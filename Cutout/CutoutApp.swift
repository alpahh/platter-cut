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
        }
    }
}
