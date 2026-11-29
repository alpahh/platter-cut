import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel
    @State private var dropTargeted = false
    @State private var showInspector = true

    var body: some View {
        Group {
            if model.source != nil {
                EditorView(model: model)
            } else {
                DropZone(targeted: dropTargeted) { model.openPanel() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inspector(isPresented: $showInspector) {
            InspectorView(model: model)
                .inspectorColumnWidth(min: 260, ideal: 300, max: 400)
        }
        .toolbar {
            if model.source != nil {
                ToolbarItemGroup(placement: .principal) {
                    Button { model.zoomOut() } label: { Label("Zoom Out", systemImage: "minus.magnifyingglass") }
                    Text("\(Int((model.displayScale * 100).rounded()))%")
                        .monospacedDigit()
                        .frame(minWidth: 48)
                    Button { model.zoomIn() } label: { Label("Zoom In", systemImage: "plus.magnifyingglass") }
                    Button("Fit") { model.zoomToFit() }
                    Button("1:1") { model.actualSize() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $dropTargeted) { model.handleDrop($0) }
        .alert("hmm", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

struct DropZone: View {
    var targeted: Bool
    var open: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.badge.plus")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(targeted ? Color.accentColor : .secondary)
            Text("Drop a screenshot")
                .font(.title2.weight(.semibold))
            Text("drag one in, paste it with ⌘V, or")
                .foregroundStyle(.secondary)
            Button("Open…", action: open)
        }
        .padding(48)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .foregroundStyle(targeted ? Color.accentColor : Color.secondary.opacity(0.5))
        }
        .padding(40)
    }
}
