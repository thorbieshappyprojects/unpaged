import SwiftUI

/// The typography controls, used in the toolbar popover and in the Settings window.
struct ReadingSettingsForm: View {
    @ObservedObject var settings: ReadingSettings

    var body: some View {
        Form {
            Section {
                Picker("Font", selection: $settings.fontFamily) {
                    Text("New York").tag(ReadingSettings.systemSerif)
                    Text("San Francisco").tag(ReadingSettings.systemFont)
                    Divider()
                    ForEach(ReadingSettings.installedSuggestions, id: \.self) { Text($0).tag($0) }
                    Divider()
                    ForEach(ReadingSettings.otherFamilies, id: \.self) { Text($0).tag($0) }
                }
                slider("Size", value: $settings.fontSize, in: ReadingSettings.fontSizeRange, step: 1, format: "%.0f pt")
            }
            Section {
                slider("Line spacing", value: $settings.lineSpacing, in: ReadingSettings.lineSpacingRange, step: 0.05, format: "%.2f")
                slider("Paragraph spacing", value: $settings.paragraphSpacing, in: ReadingSettings.paragraphSpacingRange, step: 0.1, format: "%.1f")
                slider("Words per line", value: $settings.wordsPerLine, in: ReadingSettings.wordsPerLineRange, step: 1, format: "%.0f")
                slider("Margins", value: $settings.margin, in: ReadingSettings.marginRange, step: 4, format: "%.0f pt")
            }
            Section {
                Picker("Alignment", selection: $settings.alignment) {
                    ForEach(TextAlignmentChoice.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Hyphenation", isOn: $settings.hyphenation)
                Toggle("Indent first lines", isOn: $settings.firstLineIndent)
            }
            Section {
                Picker("Theme", selection: $settings.theme) {
                    ForEach(ReadingTheme.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section {
                Button("Restore Defaults") { settings.resetToDefaults() }
            }
        }
        .formStyle(.grouped)
    }

    private func slider(
        _ title: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double, format: String
    ) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range, step: step)
                    .frame(minWidth: 140)
                Text(String(format: format, value.wrappedValue))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings = ReadingSettings.shared
    @State private var clearedCache = false

    var body: some View {
        TabView {
            ReadingSettingsForm(settings: settings)
                .tabItem { Label("Reading", systemImage: "textformat.size") }
            privacy
                .tabItem { Label("Privacy", systemImage: "lock") }
        }
        .frame(width: 520, height: 560)
    }

    private var privacy: some View {
        Form {
            Section {
                Text("Unpaged works entirely on this Mac. It has no network access, no accounts and no analytics. The text of your PDFs, including text read from scanned pages, never leaves this Mac.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                Text("To open a PDF quickly the next time, Unpaged keeps its reflowed text and your reading position in its own private storage on this Mac.")
                    .fixedSize(horizontal: false, vertical: true)
                Button(clearedCache ? "Cleared" : "Clear Stored Text") {
                    BookStore.clearCache()
                    clearedCache = true
                }
                .disabled(clearedCache)
            }
        }
        .formStyle(.grouped)
    }
}
