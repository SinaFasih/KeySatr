import AppIntents
import SwiftUI
import UIKit

@main
struct NumberRowApp: App {
    private struct DictationRequest: Identifiable {
        let id: UUID
    }

    @State private var dictation: DictationRequest?

    var body: some Scene {
        WindowGroup {
            HomeView()
                .onOpenURL { url in
                    guard url.scheme == "keysatr-dictation-test", url.host == "record",
                          let id = UUID(uuidString: url.lastPathComponent) else { return }
                    dictation = DictationRequest(id: id)
                }
                .sheet(item: $dictation) { DictationView(request: $0.id) }
        }
    }
}

struct HomeView: View {
    @State private var practice = ""
    @FocusState private var practiceFocused: Bool
    private let accent = Color(red: 0.07, green: 0.42, blue: 0.43)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 35, weight: .semibold))
                            .foregroundStyle(accent)
                        Text("KeySatr")
                            .font(.system(size: 34, weight: .bold))
                        Text("A keyboard with more room to type.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 4) {
                            ForEach(Array("1234567890"), id: \.self) { digit in
                                Text(String(digit))
                                    .font(.system(.body, design: .rounded, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 36)
                                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
                            }
                        }
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                    }
                    NavigationLink {
                        ClipboardView()
                    } label: {
                        Label("Clipboard", systemImage: "clipboard")
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Turn on your keyboard").font(.headline)
                        Text("1. Open Settings → General → Keyboard → Keyboards.")
                        Text("2. Tap Add New Keyboard and choose KeySatr.")
                        Text("3. In any supported app, hold the globe key and choose KeySatr.")
                        Text("Typing works with Full Access off. Dictation requires Full Access to return the transcript to the keyboard.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Try it here").font(.headline)
                        TextEditor(text: $practice)
                            .focused($practiceFocused)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 104)
                            .padding(8)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Keyboard practice")
                            .overlay(alignment: .topLeading) {
                                if practice.isEmpty {
                                    Text("Type a number or some text…")
                                        .foregroundStyle(.secondary)
                                        .padding(14)
                                        .allowsHitTesting(false)
                                }
                            }
                        Button("Clear practice text") { practice = "" }
                            .disabled(practice.isEmpty)
                            .font(.callout)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Personalize from the keyboard", systemImage: "slider.horizontal.3")
                            .font(.headline)
                        Text("Tap the sliders icon on KeySatr itself to change key height, font size and spacing, or to hide the number row. Tap the checkmark to return to typing.")
                        Text("Tap EN / FA to change language.")
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Private by design", systemImage: "lock.shield")
                            .font(.headline)
                        Text("Suggestions work offline. Completed words, usage counts, keyboard preferences, and text you explicitly save to Clipboard stay on this device. KeySatr does not save a typing history or send your text.")
                            .foregroundStyle(.secondary)
                        Link(destination: URL(string: "https://sinafasih.github.io/KeySatr/privacy.html")!) {
                            Label("Privacy Policy", systemImage: "arrow.up.right.square")
                                .font(.callout.weight(.semibold))
                                .padding(.vertical, 10)
                        }
                    }
                }
                .padding(20)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .keyboard) {
                    Button("Done") { practiceFocused = false }
                }
            }
        }
        .tint(accent)
    }
}

private struct ClipboardEntry: Codable, Identifiable {
    var id = UUID()
    let text: String
    var date = Date()
}

private enum ClipboardStore {
    static let key = "numberrow.clipboard.entries"
    static let limit = 50

    static func entries(from data: Data) -> [ClipboardEntry] {
        (try? JSONDecoder().decode([ClipboardEntry].self, from: data)) ?? []
    }

    @MainActor
    static func save(_ text: String) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SaveError.emptyText
        }
        guard text.utf8.count <= 32_768 else { throw SaveError.textTooLarge }
        let defaults = UserDefaults.standard
        var items = entries(from: defaults.data(forKey: key) ?? Data())
        items.removeAll { $0.text == text }
        items.insert(ClipboardEntry(text: text), at: 0)
        defaults.set(try JSONEncoder().encode(Array(items.prefix(limit))), forKey: key)
    }

    private enum SaveError: LocalizedError {
        case emptyText
        case textTooLarge

        var errorDescription: String? {
            switch self {
            case .emptyText: return "Choose some text to save."
            case .textTooLarge: return "This text is too long to save to KeySatr Clipboard."
            }
        }
    }
}

struct SaveToNumberRowClipboard: AppIntent {
    static let title: LocalizedStringResource = "ذخیره در Clipboard KeySatr"
    static let description = IntentDescription("Save shared text to your private KeySatr clipboard and pass it to the next Shortcut action.")

    @Parameter(title: "متن")
    var text: String

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$text) to KeySatr Clipboard")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        try await ClipboardStore.save(text)
        return .result(value: text)
    }
}

private struct ClipboardView: View {
    @AppStorage(ClipboardStore.key) private var data = Data()

    var body: some View {
        let entries = ClipboardStore.entries(from: data)
        List {
            Section("متن‌های ذخیره‌شده") {
                if entries.isEmpty {
                    Text("هنوز متنی ذخیره نشده است.")
                        .foregroundStyle(.secondary)
                }
                ForEach(entries) { entry in
                    Button {
                        UIPasteboard.general.setItems(
                            [["public.utf8-plain-text": entry.text]],
                            options: [.localOnly: true]
                        )
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.text).lineLimit(3)
                                Text(entry.date, style: .relative)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "doc.on.doc")
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityHint("متن را کپی می‌کند")
                }
                .onDelete { offsets in
                    var remaining = entries
                    remaining.remove(atOffsets: offsets)
                    if let encoded = try? JSONEncoder().encode(remaining) { data = encoded }
                }
            }
            Section("تنظیم منوی Share") {
                Text("در Shortcuts میان‌بری به اسم «Clipboard» بساز و Show in Share Sheet را برای Text روشن کن.")
                Text("ورودی Shortcut Input را به اکشن «ذخیره در Clipboard KeySatr» بده و خروجی آن را به Copy to Clipboard وصل کن.")
            }
        }
        .navigationTitle("Clipboard")
    }
}
