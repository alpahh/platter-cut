import SwiftUI

struct ContentView: View {
    var body: some View {
        ContentUnavailableView(
            "Drop a screenshot",
            systemImage: "photo.badge.plus",
            description: Text("drag one in, paste it, or open a file")
        )
    }
}
