import SwiftUI

@main
struct CutoutApp: App {
    var body: some Scene {
        Window("Cutout", id: "main") {
            ContentView()
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowToolbarStyle(.unified)
    }
}
