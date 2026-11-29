import AppKit
import SwiftUI

struct EditCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { Pasteboard.forward(#selector(NSText.cut(_:))) }
                .keyboardShortcut("x")
            Button("Copy") { Pasteboard.forward(#selector(NSText.copy(_:))) }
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
