import SwiftUI

@main
struct UnpagedApp: App {
    var body: some Scene {
        DocumentGroup(viewing: PDFFile.self) { configuration in
            ReaderView(file: configuration.document)
        }
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Bigger Text") { ReadingSettings.shared.biggerText() }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Smaller Text") { ReadingSettings.shared.smallerText() }
                    .keyboardShortcut("-", modifiers: .command)
                Divider()
            }
        }

        Settings {
            SettingsView()
        }
    }
}
