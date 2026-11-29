import AppKit
import SwiftUI

struct EditCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .saveItem) {
            Button("Save Cutout…") { model.saveCutout() }
                .keyboardShortcut("s")
                .disabled(model.geometry == nil)
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { Pasteboard.forward(#selector(NSText.cut(_:))) }
                .keyboardShortcut("x")
            Button("Copy") {
                if Pasteboard.isEditingText {
                    Pasteboard.forward(#selector(NSText.copy(_:)))
                } else {
                    model.copyCutout()
                }
            }
            .keyboardShortcut("c")
            Button("Paste") {
                if Pasteboard.isEditingText {
                    Pasteboard.forward(#selector(NSText.paste(_:)))
                } else {
                    model.pasteScreenshot()
                }
            }
            .keyboardShortcut("v")
            Button("Select All") { Pasteboard.forward(#selector(NSText.selectAll(_:))) }
                .keyboardShortcut("a")
        }
    }
}
