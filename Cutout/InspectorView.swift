import CutoutEngine
import SwiftUI

struct InspectorView: View {
    @Bindable var model: AppModel
    @AppStorage("advancedMode") private var advanced = false

    private let numberFormat = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))

    var body: some View {
        Form {
            Section("Card") {
                Picker("Type", selection: Binding(get: { model.kind }, set: { model.setKind($0) })) {
                    Text("Player").tag(CardKind.lockScreenPlayer)
                    Text("Share card").tag(CardKind.shareCard)
                }
                .pickerStyle(.segmented)
                if model.kind == .lockScreenPlayer {
                    Toggle("Mini cover", isOn: Binding(
                        get: { model.layout?.artwork != nil },
                        set: { model.miniCover = $0 }
                    ))
                }
                HStack {
                    Button("Find It Again") { Task { await model.detect(kind: model.kind) } }
                    if model.detecting { ProgressView().controlSize(.small) }
                }
                if let note = model.detectionNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section("Style") {
                if advanced {
                    Picker("Style", selection: $model.style) {
                        Text("Glass").tag(OutputStyle.glass)
                        Text("Exact").tag(OutputStyle.exact)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                if model.style == .glass {
                    LabeledContent("Tint") {
                        HStack {
                            Slider(value: $model.tintOpacity, in: 0...1)
                            Text("\(Int((model.tintOpacity * 100).rounded()))%")
                                .monospacedDigit()
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                    LabeledContent("Rim") {
                        HStack {
                            Slider(value: $model.rimOpacity, in: 0...1)
                            Text(model.rimOpacity == 0 ? "off" : "\(Int((model.rimOpacity * 100).rounded()))%")
                                .monospacedDigit()
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                } else {
                    Toggle("Clean edges", isOn: $model.defringe)
                }
            }

            Section("Result") {
                PreviewView(model: model)
            }

            Section("Export") {
                Toggle("Convert to sRGB", isOn: $model.exportSRGB)
                HStack {
                    Button("Copy") { model.copyCutout() }
                    Button("Save…") { model.saveCutout() }
                    if advanced {
                        Button("Save Both…") { model.saveBoth() }
                    }
                }
                .disabled(model.cutout == nil)
                if let item = model.shareItem, let cutout = model.cutout {
                    ShareLink(item: item, preview: SharePreview(model.exportName, image: Image(decorative: cutout, scale: 1)))
                }
            }

            Section("Frame") {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        field("X", rect({ $0.minX }, { $0.origin.x = $1 }))
                        field("Y", rect({ $0.minY }, { $0.origin.y = $1 }))
                    }
                    GridRow {
                        field("W", rect({ $0.width }, { $0.size.width = max(1, $1) }))
                        field("H", rect({ $0.height }, { $0.size.height = max(1, $1) }))
                    }
                }
            }

            Section("Corners") {
                LabeledContent("Radius") {
                    HStack {
                        Slider(value: radius, in: 0...max(1, Double(model.geometry?.maximumCornerRadius ?? 1)))
                        TextField("", value: radius, format: numberFormat)
                            .frame(width: 64)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Picker("Style", selection: cornerStyle) {
                    Text("Continuous").tag(CornerStyle.continuous)
                    Text("Circular").tag(CornerStyle.circular)
                }
                .pickerStyle(.segmented)
            }

            Section {
                Text("arrows move the frame. click an edge or corner handle first to nudge only that bit. shift = 10px, option = ¼px, esc = back to whole frame")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onChange(of: advanced, initial: true) {
            if !advanced { model.style = .glass }
        }
        .disabled(model.geometry == nil)
        .task(id: model.previewKey) {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            await model.refreshCutout()
        }
    }

    private func field(_ label: String, _ value: Binding<Double>) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 14, alignment: .leading)
            TextField(label, value: value, format: numberFormat)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
        }
    }

    private func rect(_ get: @escaping (CGRect) -> CGFloat, _ set: @escaping (inout CGRect, CGFloat) -> Void) -> Binding<Double> {
        Binding(
            get: { Double(model.geometry.map { get($0.rect) } ?? 0) },
            set: { newValue in
                guard newValue.isFinite, var rect = model.geometry?.rect else { return }
                set(&rect, CGFloat(newValue))
                model.setRect(rect)
            }
        )
    }

    private var radius: Binding<Double> {
        Binding(
            get: { Double(model.geometry?.effectiveCornerRadius ?? 0) },
            set: { newValue in
                guard newValue.isFinite, var g = model.geometry else { return }
                g.cornerRadius = min(max(0, CGFloat(newValue)), g.maximumCornerRadius)
                model.geometry = g
            }
        )
    }

    private var cornerStyle: Binding<CornerStyle> {
        Binding(
            get: { model.geometry?.cornerStyle ?? .continuous },
            set: { model.geometry?.cornerStyle = $0 }
        )
    }
}
