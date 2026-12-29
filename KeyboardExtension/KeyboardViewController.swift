import UIKit
import SwiftUI

private struct DictationLink: View {
    @Environment(\.openURL) private var openURL
    let requestURL: () -> URL?

    var body: some View {
        Button {
            if let url = requestURL() { openURL(url) }
        } label: {
            Image(systemName: "mic")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("KeySatr dictation")
        .tint(Color(uiColor: KeyboardPalette.ink))
    }
}

final class KeyboardViewController: UIInputViewController {
    private struct SuggestionInput: Equatable {
        let prefix: String
        let preceding: [String]
        let language: KeyboardLanguage
        let autocorrect: Bool
        let dictionaryReady: Bool
    }

    private var settings = KeyboardSettings.load()
    private let root = UIStackView()
    private let toolbar = UIStackView()
    private var dictationLinkHost: UIViewController?

    private struct PendingDictation: Codable {
        let id: UUID
        let document: UUID
        let before: String?
        let after: String?
        let created: Date

    }
    private let pendingDictationKey = "keysatr.experimental.pending-dictation"

    private func beginDictation() -> URL? {
        guard hasFullAccess else { return nil }
        let proxy = textDocumentProxy
        guard proxy.selectedText?.isEmpty != false else { return nil }
        let request = PendingDictation(id: UUID(), document: proxy.documentIdentifier,
                                       before: proxy.documentContextBeforeInput, after: proxy.documentContextAfterInput,
                                       created: Date())
        guard let encoded = try? JSONEncoder().encode(request) else { return nil }
        DictationHandoff.clear()
        UserDefaults.standard.set(encoded, forKey: pendingDictationKey)
        return URL(string: "keysatr-dictation-test://record/" + request.id.uuidString)
    }

    private func pendingDictationResult() -> (request: PendingDictation, text: String)? {
        guard hasFullAccess, let data = UserDefaults.standard.data(forKey: pendingDictationKey),
              let request = try? JSONDecoder().decode(PendingDictation.self, from: data) else { return nil }
        if Date().timeIntervalSince(request.created) > 180 {
            UserDefaults.standard.removeObject(forKey: pendingDictationKey)
            DictationHandoff.clear()
            return nil
        }
        guard let text = DictationHandoff.text(for: request.id), !text.isEmpty else { return nil }
        return (request, text)
    }

    private func insertPendingDictation(confirmed: Bool = false) {
        guard let result = pendingDictationResult() else { return }
        let proxy = textDocumentProxy
        guard proxy.selectedText?.isEmpty != false else { return }
        if !confirmed {
            guard proxy.documentIdentifier == result.request.document,
                  (proxy.documentContextBeforeInput ?? "") == (result.request.before ?? ""),
                  (proxy.documentContextAfterInput ?? "") == (result.request.after ?? "") else { return }
        }
        UserDefaults.standard.removeObject(forKey: pendingDictationKey)
        DictationHandoff.clear()
        typedWord = ""
        insert(result.text)
    }

    private let suggestionHeader = UIStackView()
    private let suggestionBar = UIStackView()
    private let body = UIView()
    private var suggestionButtons: [KeyButton] = []
    private var candidates: [String] = []
    private var previousSuggestionInput: SuggestionInput?
    private var typoSearch: Task<Void, Never>?
    private var typoInput: SuggestionInput?
    private var typoMatches: WordCompletion.TypoMatches?
    private var readyDictionaries: Set<KeyboardLanguage> = []
    private var loadingDictionaries: Set<KeyboardLanguage> = []
    private let suggestionRanks = [1, 0, 2]
    private var completion = WordCompletion()
    private var typedWord = ""
    private var lastCorrection: (original: String, inserted: String)?
    private var editingRestoredWord = false
    private var heightConstraint: NSLayoutConstraint?
    private var letters: [KeyButton] = []
    private var shiftButton: KeyButton?
    private var renderedShift: Bool?
    private var renderedCapsLock = false
    private var keyPreview: UIView?
    private weak var previewedKey: KeyButton?
    private var returnButton: KeyButton?
    private var languageButton: KeyButton?
    private var settingsOpen = false
    private var colorsOpen = false
    private var editsAccentColor = true
    private var symbolsOpen = false
    private var moreSymbols = false
    private var emojiOpen = false
    private var emojiCategory = 0
    private weak var emojiTonePicker: UIView?
    private var emojiHistory = EmojiHistory()
    private var persianShifted = false
    private var englishShiftOverride: Bool?
    private var capsLocked = false
    private var lastShiftTap: TimeInterval = 0
    private var lastSpaceTap: TimeInterval?
    private var suggestionSpace: (document: UUID, before: String, after: String?)?
    private var deleteTimer: Timer?
    private var wordsDeletedDuringHold = 0
    private var lastCompact: Bool?
    private var lastNeedsGlobe: Bool?
    private var letterKeyColor: UIColor { settings.letterColor?.color ?? KeyboardPalette.key }
    private var accentKeyColor: UIColor { settings.accentColor?.color ?? KeyboardPalette.control }

    private var shifted: Bool {
        guard settings.language == .english else { return persianShifted }
        if capsLocked { return true }
        if let englishShiftOverride { return englishShiftOverride }

        let context = textDocumentProxy.documentContextBeforeInput ?? ""
        switch textDocumentProxy.autocapitalizationType ?? .sentences {
        case .none:
            return false
        case .allCharacters:
            return true
        case .words:
            return context.last?.isWhitespace ?? true
        case .sentences:
            guard let last = context.last else { return true }
            guard last.isWhitespace else { return false }
            let trailingWhitespace = context.reversed().prefix(while: { $0.isWhitespace })
            if trailingWhitespace.contains(where: { $0.isNewline }) { return true }
            guard let previous = context.last(where: { !$0.isWhitespace }) else { return true }
            return ".!?؟".contains(previous)
        @unknown default:
            return false
        }
    }

    private var compact: Bool { traitCollection.verticalSizeClass == .compact }
    private var rowCount: CGFloat {
        if emojiOpen { return 5 }
        if symbolsOpen { return 5 }
        return settings.showNumbers ? 5 : 4
    }
    private var showsSuggestions: Bool { !settingsOpen && !symbolsOpen && !emojiOpen }
    private var effectiveHeight: CGFloat { compact ? min(settings.keyHeight, 41) : settings.keyHeight }
    private var desiredHeight: CGFloat {
        let keyboardHeight = 32 + 12 + rowCount * effectiveHeight + (rowCount - 1) * settings.keySpacing
        return settingsOpen ? max(keyboardHeight, compact ? 200 : 264) : keyboardHeight
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = KeyboardPalette.background
        inputView?.allowsSelfSizing = true
        root.axis = .vertical
        root.spacing = 4
        root.translatesAutoresizingMaskIntoConstraints = false
        root.semanticContentAttribute = .forceLeftToRight
        toolbar.axis = .horizontal
        toolbar.alignment = .fill
        toolbar.spacing = 5
        toolbar.semanticContentAttribute = .forceLeftToRight
        let header = UIView()
        root.addArrangedSubview(header)
        pin(toolbar, in: header)
        pin(suggestionHeader, in: header)
        root.addArrangedSubview(body)
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
            header.heightAnchor.constraint(equalToConstant: 32)
        ])
        buildSuggestionBar()
        let constraint = view.heightAnchor.constraint(equalToConstant: desiredHeight)
        constraint.priority = UILayoutPriority(999)
        constraint.isActive = true
        heightConstraint = constraint
        rebuildToolbar()
        rebuildBody()
        prepareDictionary(for: settings.language)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateHeight()
        updateReturnKey()
        if settings.language == .english { refreshLetterLabels() }
        updateSuggestions()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        insertPendingDictation()
        rebuildToolbar()
        updateSuggestions(force: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDelete()
        lastSpaceTap = nil
        suggestionSpace = nil
        typedWord = ""
        lastCorrection = nil
        editingRestoredWord = false
        typoSearch?.cancel()
        typoInput = nil
        typoMatches = nil
        previousSuggestionInput = nil
        clearKeyPreview()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if lastCompact != compact {
            lastCompact = compact
            updateHeight()
        }
        if lastNeedsGlobe != needsInputModeSwitchKey {
            lastNeedsGlobe = needsInputModeSwitchKey
            rebuildToolbar()
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        insertPendingDictation()
        updateReturnKey()
        if settings.language == .english { refreshLetterLabels() }
        updateSuggestions()
    }

    private var completionPrefix: String? {
        let proxy = textDocumentProxy
        guard proxy.selectedText?.isEmpty != false,
              proxy.documentContextAfterInput?.first.map(WordCompletion.isWordCharacter) != true else { return nil }
        switch proxy.keyboardType {
        case .emailAddress, .URL, .webSearch, .twitter, .asciiCapableNumberPad, .numberPad, .decimalPad, .phonePad, .namePhonePad:
            return nil
        default:
            return WordCompletion.prefix(in: proxy.documentContextBeforeInput)
        }
    }

    private var autocorrectionEnabled: Bool {
        settings.autocorrect && textDocumentProxy.autocorrectionType != .no
    }

    private func buildSuggestionBar() {
        suggestionHeader.axis = .horizontal
        suggestionHeader.spacing = 4
        suggestionHeader.semanticContentAttribute = .forceLeftToRight
        suggestionBar.axis = .horizontal
        suggestionBar.distribution = .fillEqually
        suggestionBar.spacing = 4
        for rank in suggestionRanks {
            let suggestion = button("", size: 16, color: letterKeyColor) { [weak self] in
                self?.acceptSuggestion(at: rank)
            }
            suggestionButtons.append(suggestion)
            suggestionBar.addArrangedSubview(suggestion)
        }
    }

    private func prepareDictionary(for language: KeyboardLanguage) {
        guard !readyDictionaries.contains(language), loadingDictionaries.insert(language).inserted else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            WordCompletion.prepareDictionary(for: language)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.loadingDictionaries.remove(language)
                self.readyDictionaries.insert(language)
                if self.settings.language == language { self.updateSuggestions() }
            }
        }
    }

    private func updateSuggestions(force: Bool = false) {
        let activePrefix = showsSuggestions ? completionPrefix : nil
        let prefix = activePrefix ?? ""
        let context = textDocumentProxy.documentContextBeforeInput
        let followsSpace = context?.last == " " || context?.last == "\t"
        let preceding = activePrefix != nil && (!prefix.isEmpty || followsSpace)
            ? WordCompletion.precedingWords(in: context, excluding: prefix) : []
        let input = SuggestionInput(prefix: prefix, preceding: preceding,
                                    language: settings.language, autocorrect: autocorrectionEnabled,
                                    dictionaryReady: readyDictionaries.contains(settings.language))
        guard force || input != previousSuggestionInput else { return }
        previousSuggestionInput = input
        suggestionBar.semanticContentAttribute = settings.language == .persian ? .forceRightToLeft : .forceLeftToRight
        candidates = completion.suggestions(for: input.prefix, language: input.language,
                                             autocorrect: input.autocorrect, includeDictionary: input.dictionaryReady,
                                             preceding: input.preceding)
        if input != typoInput {
            typoSearch?.cancel()
            typoInput = nil
            typoMatches = nil
            if candidates.isEmpty, input.autocorrect, input.dictionaryReady,
               completion.canSearchForTypos(in: input.prefix, language: input.language) {
                searchForTypos(input)
            }
        }
        if candidates.isEmpty, let typoMatches {
            candidates = typoMatches.words
        }
        let hasSuggestions = !candidates.isEmpty && pendingDictationResult() == nil
        toolbar.isHidden = hasSuggestions
        suggestionHeader.isHidden = !hasSuggestions
        for (button, rank) in zip(suggestionButtons, suggestionRanks) {
            let word = candidates.indices.contains(rank) ? candidates[rank] : ""
            button.setTitle(word, for: .normal)
            button.accessibilityLabel = word
            button.isEnabled = !word.isEmpty
            button.isAccessibilityElement = !word.isEmpty
            button.restingColor = word.isEmpty ? .clear : (rank == 0 ? accentKeyColor : letterKeyColor)
        }
    }

    private func searchForTypos(_ input: SuggestionInput) {
        typoInput = input
        typoSearch = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 65_000_000) } catch { return }
            let worker = Task.detached(priority: .userInitiated) {
                WordCompletion.searchForTypos(in: input.prefix, language: input.language) { Task.isCancelled }
            }
            let matches = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled, let self, self.typoInput == input else { return }
            self.typoMatches = matches
            self.updateSuggestions(force: true)
        }
    }

    private func acceptSuggestion(at index: Int) {
        updateSuggestions()
        guard candidates.indices.contains(index), let prefix = previousSuggestionInput?.prefix else { return }
        let word = candidates[index]
        typedWord = ""
        completion.record(word, language: settings.language, preceding: previousSuggestionInput?.preceding ?? [])
        previousSuggestionInput = nil
        for _ in prefix { textDocumentProxy.deleteBackward() }
        insert(word + " ")
        let proxy = textDocumentProxy
        if let before = proxy.documentContextBeforeInput, before.hasSuffix(word + " ") {
            suggestionSpace = (proxy.documentIdentifier, before, proxy.documentContextAfterInput)
        }
        englishShiftOverride = nil
        if settings.language == .english { refreshLetterLabels() }
    }

    private func updateHeight() {
        heightConstraint?.constant = desiredHeight
        view.setNeedsLayout()
    }

    private func button(_ title: String, size: CGFloat = 15, color: UIColor? = nil,
                        action: @escaping () -> Void) -> KeyButton {
        let b = KeyButton(title: title, fontSize: size, color: color ?? accentKeyColor)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func iconButton(_ image: String, label: String, action: @escaping () -> Void) -> KeyButton {
        let b = button("", action: action)
        b.setImage(UIImage(systemName: image), for: .normal)
        b.accessibilityLabel = label
        return b
    }

    private func rebuildToolbar() {
        dictationLinkHost?.willMove(toParent: nil)
        dictationLinkHost?.view.removeFromSuperview()
        dictationLinkHost?.removeFromParent()
        dictationLinkHost = nil
        toolbar.arrangedSubviews.forEach { toolbar.removeArrangedSubview($0); $0.removeFromSuperview() }
        suggestionHeader.arrangedSubviews.forEach {
            suggestionHeader.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        if needsInputModeSwitchKey {
            let globe = globeButton()
            toolbar.addArrangedSubview(globe)
            globe.widthAnchor.constraint(equalToConstant: 38).isActive = true
        }
        let lang = makeLanguageButton()
        toolbar.addArrangedSubview(lang)
        lang.widthAnchor.constraint(equalToConstant: 42).isActive = true
        languageButton = lang

        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        toolbar.addArrangedSubview(spacer)

        if pendingDictationResult() != nil {
            let insert = iconButton("text.append", label: "Insert dictation here") { [weak self] in
                guard let self else { return }
                self.insertPendingDictation(confirmed: true)
                self.rebuildToolbar()
                self.updateSuggestions(force: true)
            }
            toolbar.addArrangedSubview(insert)
            insert.widthAnchor.constraint(equalToConstant: 38).isActive = true
        } else if hasFullAccess {
            let link = DictationLink { [weak self] in self?.beginDictation() }
            let host = UIHostingController(rootView: link)
            addChild(host)
            host.view.backgroundColor = .clear
            toolbar.addArrangedSubview(host.view)
            host.view.widthAnchor.constraint(equalToConstant: 38).isActive = true
            host.didMove(toParent: self)
            dictationLinkHost = host
        }

        let setting = iconButton(settingsOpen ? "checkmark" : "slider.horizontal.3",
                                 label: settingsOpen ? "Done with keyboard settings" : "Keyboard settings") { [weak self] in
            self?.toggleSettings()
        }
        toolbar.addArrangedSubview(setting)
        setting.widthAnchor.constraint(equalToConstant: 40).isActive = true

        let dismiss = iconButton("keyboard.chevron.compact.down", label: "Dismiss keyboard") { [weak self] in self?.dismissKeyboard() }
        toolbar.addArrangedSubview(dismiss)
        dismiss.widthAnchor.constraint(equalToConstant: 38).isActive = true

        let leading = needsInputModeSwitchKey ? globeButton() : makeLanguageButton()
        let trailing = iconButton("slider.horizontal.3", label: "Keyboard settings") { [weak self] in
            self?.toggleSettings()
        }
        for item in [leading, suggestionBar, trailing] {
            suggestionHeader.addArrangedSubview(item)
        }
        leading.widthAnchor.constraint(equalToConstant: 34).isActive = true
        trailing.widthAnchor.constraint(equalTo: leading.widthAnchor).isActive = true
    }

    private func refreshToolbarColors() {
        for case let key as KeyButton in toolbar.arrangedSubviews + suggestionHeader.arrangedSubviews {
            key.restingColor = accentKeyColor
        }
    }

    private func globeButton() -> KeyButton {
        let globe = KeyButton(title: "", fontSize: 16, color: accentKeyColor)
        globe.setImage(UIImage(systemName: "globe"), for: .normal)
        globe.accessibilityLabel = "Switch system keyboard"
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        return globe
    }

    private var nextLanguage: KeyboardLanguage {
        settings.language == .english ? .persian : .english
    }

    private func makeLanguageButton() -> KeyButton {
        let lang = button(nextLanguage.title) { [weak self] in self?.toggleLanguage() }
        lang.accessibilityLabel = nextLanguage == .english ? "Switch to English" : "Switch to Persian"
        lang.accessibilityValue = settings.language == .english ? "English" : "Persian"
        return lang
    }

    private func toggleSettings() {
        settingsOpen.toggle()
        colorsOpen = false
        rebuildToolbar()
        rebuildBody()
    }

    private func toggleLanguage() {
        settings.language = nextLanguage
        settings.save()
        prepareDictionary(for: settings.language)
        persianShifted = false
        englishShiftOverride = nil
        lastShiftTap = 0
        lastSpaceTap = nil
        typedWord = ""
        lastCorrection = nil
        editingRestoredWord = false
        capsLocked = false
        symbolsOpen = false
        moreSymbols = false
        emojiOpen = false
        rebuildToolbar()
        rebuildBody()
    }

    private func rebuildBody() {
        stopDelete()
        clearKeyPreview()
        body.subviews.forEach { $0.removeFromSuperview() }
        letters.removeAll()
        shiftButton = nil
        renderedShift = nil
        returnButton = nil
        if settingsOpen {
            buildSettingsPanel()
        } else if emojiOpen {
            buildEmojiPanel()
        } else {
            buildKeys()
        }
        updateSuggestions(force: true)
        updateHeight()
    }

    private func pin(_ child: UIView, in parent: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(child)
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor)
        ])
    }

    private func makeRow(_ entries: [(KeyButton, CGFloat)]) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.spacing = settings.keySpacing
        row.semanticContentAttribute = .forceLeftToRight
        entries.forEach { row.addArrangedSubview($0.0) }
        if let first = entries.first {
            for (b, weight) in entries.dropFirst() {
                b.widthAnchor.constraint(equalTo: first.0.widthAnchor, multiplier: weight / first.1).isActive = true
            }
        }
        return row
    }

    private func charKey(_ value: String) -> KeyButton {
        let k = KeyButton(title: value, fontSize: settings.fontSize, color: letterKeyColor)
        k.keyValue = value
        k.highlightChanged = { [weak self] key in self?.updateKeyPreview(for: key) }
        k.addAction(UIAction { [weak self, weak k] _ in
            guard let self, let k else { return }
            self.insert(k.keyValue, isLetter: k.isLetter)
        }, for: .touchUpInside)
        return k
    }

    private func updateKeyPreview(for key: KeyButton) {
        if !key.isHighlighted {
            guard previewedKey === key, let preview = keyPreview else { return }
            previewedKey = nil
            keyPreview = nil
            let duration = UIAccessibility.isReduceMotionEnabled ? 0 : 0.04
            UIView.animate(withDuration: duration, animations: {
                preview.alpha = 0
            }, completion: { _ in
                preview.removeFromSuperview()
            })
            return
        }

        clearKeyPreview()
        let keyFrame = key.convert(key.bounds, to: view)
        guard view.bounds.width > 8, !keyFrame.isEmpty else { return }
        let width = min(max(keyFrame.width * 1.55, 46), view.bounds.width - 8)
        let height = max(keyFrame.height * 1.35, settings.fontSize * 1.6 + 12)
        let x = min(max(keyFrame.midX - width / 2, 4), view.bounds.width - width - 4)
        let y = max(keyFrame.minY - height - 3, 0)
        let preview = UIView(frame: CGRect(x: x, y: y, width: width, height: height))
        preview.backgroundColor = key.restingColor
        preview.layer.cornerRadius = key.layer.cornerRadius * 1.5
        preview.layer.cornerCurve = .continuous
        preview.layer.shadowColor = UIColor.black.cgColor
        preview.layer.shadowOpacity = 0.18
        preview.layer.shadowRadius = 4
        preview.layer.shadowOffset = CGSize(width: 0, height: 2)
        preview.isUserInteractionEnabled = false
        preview.accessibilityElementsHidden = true

        let label = UILabel(frame: preview.bounds.insetBy(dx: 4, dy: 0))
        label.text = display(key.keyValue)
        label.font = .systemFont(ofSize: settings.fontSize * 1.6, weight: .medium)
        label.textAlignment = .center
        label.textColor = KeyboardPalette.readableInk(on: key.restingColor)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.65
        preview.addSubview(label)
        view.addSubview(preview)
        keyPreview = preview
        previewedKey = key

        if !UIAccessibility.isReduceMotionEnabled {
            preview.transform = CGAffineTransform(translationX: 0, y: 5).scaledBy(x: 0.86, y: 0.86)
            UIView.animate(withDuration: 0.09, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                preview.transform = .identity
            }
        }
    }

    private func clearKeyPreview() {
        keyPreview?.removeFromSuperview()
        keyPreview = nil
        previewedKey = nil
    }

    private func insert(_ value: String, isLetter: Bool = false) {
        let proxy = textDocumentProxy
        if let space = suggestionSpace, value.count == 1, "?!؟.،,؛;:…".contains(value),
           proxy.documentIdentifier == space.document,
           proxy.selectedText?.isEmpty != false,
           proxy.documentContextBeforeInput == space.before,
           proxy.documentContextAfterInput == space.after {
            proxy.deleteBackward()
        }
        suggestionSpace = nil
        lastSpaceTap = nil
        lastCorrection = nil
        var text = value
        if let prefix = completionPrefix, prefix == typedWord {
            if value.allSatisfy(WordCompletion.isWordCharacter) {
                typedWord += value
            } else {
                if let first = value.first, first.isWhitespace || ".,!?،؟؛:;…".contains(first) {
                    let language = settings.language
                    let preceding = WordCompletion.precedingWords(in: textDocumentProxy.documentContextBeforeInput,
                                                                  excluding: prefix)
                    var replacement: String?
                    if autocorrectionEnabled, !editingRestoredWord, readyDictionaries.contains(language),
                       completion.canAutocorrect(prefix, language: language) {
                        if value == " " {
                            updateSuggestions()
                            if previousSuggestionInput?.prefix == prefix {
                                replacement = candidates.first
                            }
                        }
                        let deeperCorrection = typoInput?.prefix == prefix && typoInput?.language == language
                            ? typoMatches?.automatic : nil
                        replacement = replacement ?? completion.correction(for: prefix, language: language) ?? deeperCorrection
                    }
                    if let corrected = replacement {
                        for _ in prefix { textDocumentProxy.deleteBackward() }
                        text = corrected + value
                        lastCorrection = (prefix, text)
                        completion.record(corrected, language: language, preceding: preceding)
                    } else if !editingRestoredWord || value == " " {
                        completion.record(typedWord, language: language, confirmed: editingRestoredWord, preceding: preceding)
                    }
                    previousSuggestionInput = nil
                }
                typedWord = ""
                editingRestoredWord = false
            }
        } else {
            typedWord = ""
            editingRestoredWord = false
        }
        textDocumentProxy.insertText(text)
        if settings.language == .english {
            if isLetter { englishShiftOverride = nil }
            lastShiftTap = 0
            refreshLetterLabels()
        } else if isLetter && persianShifted {
            persianShifted = false
            rebuildBody()
            return
        }
        updateSuggestions()
    }

    private func insertSpace() {
        let now = ProcessInfo.processInfo.systemUptime
        let proxy = textDocumentProxy
        let context = proxy.documentContextBeforeInput
        let trailingSpaces = context?.reversed().prefix(while: { $0 == " " }).count ?? 0
        if let lastSpaceTap, now - lastSpaceTap < 0.5, trailingSpaces > 0,
           proxy.selectedText?.isEmpty != false,
           let previous = context?.dropLast(trailingSpaces).last,
           !previous.isWhitespace, !".!?؟,،;؛:…".contains(previous) {
            for _ in 0..<trailingSpaces { proxy.deleteBackward() }
            insert(". ")
        } else {
            insert(" ")
            lastSpaceTap = now
        }
        if symbolsOpen {
            symbolsOpen = false
            moreSymbols = false
            rebuildBody()
        }
    }

    private func buildKeys() {
        let grid = UIStackView()
        grid.axis = .vertical
        grid.distribution = .fillEqually
        grid.spacing = settings.keySpacing
        grid.semanticContentAttribute = .forceLeftToRight
        pin(grid, in: body)
        if settings.showNumbers || symbolsOpen {
            let digits = KeyboardLayout.numbers(language: settings.language, localized: settings.persianDigits)
            grid.addArrangedSubview(makeRow(digits.map { (charKey($0), 1) }))
        }
        let rows = symbolsOpen ? KeyboardLayout.symbols(language: settings.language, more: moreSymbols) :
            KeyboardLayout.letters(language: settings.language, shifted: shifted)
        for (i, values) in rows.enumerated() {
            var entries: [(KeyButton, CGFloat)] = []
            if symbolsOpen && i == rows.count - 1 {
                let next = button(moreSymbols ? "123" : "#+=") { [weak self] in
                    guard let self else { return }
                    self.moreSymbols.toggle()
                    self.rebuildBody()
                }
                next.accessibilityLabel = moreSymbols ? "Common symbols" : "More symbols"
                entries.append((next, 1.1))
            }
            if i == 2 && !symbolsOpen {
                let shift = iconButton("arrow.up", label: "Shift") { [weak self] in self?.toggleShift() }
                shiftButton = shift
                entries.append((shift, 1.25))
            }
            for (j, value) in values.enumerated() {
                let key = charKey(value)
                if !symbolsOpen {
                    key.isLetter = true
                    key.letterRow = i
                    key.letterColumn = j
                    // Combining marks need a dotted circle to remain legible.
                    key.setTitle(display(value), for: .normal)
                    letters.append(key)
                }
                entries.append((key, 1))
            }
            if i == rows.count - 1 { entries.append((makeDeleteKey(), 1.35)) }
            grid.addArrangedSubview(makeRow(entries))
        }
        var bottom: [(KeyButton, CGFloat)] = []
        let mode = button(symbolsOpen ? (settings.language == .english ? "ABC" : "ابج") : "123") { [weak self] in
            guard let self else { return }
            self.symbolsOpen.toggle()
            self.moreSymbols = false
            self.persianShifted = false
            self.englishShiftOverride = nil
            self.lastShiftTap = 0
            self.capsLocked = false
            self.rebuildBody()
        }
        mode.accessibilityLabel = symbolsOpen ? "Letters" : "Symbols"
        bottom.append((mode, 1.4))
        let emoji = iconButton("face.smiling", label: "Emoji") { [weak self] in
            self?.emojiOpen = true
            if self?.emojiHistory.recent.isEmpty == true { self?.emojiCategory = 1 }
            self?.rebuildBody()
        }
        bottom.append((emoji, 1))
        if !symbolsOpen {
            bottom.append((charKey(settings.language == .persian ? "،" : ","), 0.8))
        }
        let space = button(settings.language == .english ? "space" : "فاصله", size: 16, color: letterKeyColor) { [weak self] in self?.insertSpace() }
        space.accessibilityLabel = "Space"
        bottom.append((space, settings.language == .english ? 4.3 : 3.3))
        if settings.language == .persian {
            let half = button("نیم", size: 12, color: letterKeyColor) { [weak self] in self?.insert("\u{200C}") }
            half.accessibilityLabel = "Persian half-space"
            bottom.append((half, 1))
        }
        if !symbolsOpen { bottom.append((charKey("."), 0.8)) }
        let ret = button("return", color: accentKeyColor) { [weak self] in self?.insert("\n") }
        returnButton = ret
        bottom.append((ret, 1.5))
        grid.addArrangedSubview(makeRow(bottom))
        refreshLetterLabels()
        updateReturnKey()
    }

    private func buildEmojiPanel() {
        let panel = UIStackView()
        panel.axis = .vertical
        panel.spacing = settings.keySpacing
        panel.semanticContentAttribute = .forceLeftToRight
        pin(panel, in: body)

        let category = KeyboardLayout.emoji[emojiCategory]
        var glyphs = emojiCategory == 0 ? emojiHistory.recent : category.glyphs.split(separator: " ").map(String.init)
        if category.title == "Flags" { glyphs += KeyboardLayout.countryFlags }

        let area = UIView()
        panel.addArrangedSubview(area)
        if glyphs.isEmpty {
            let empty = UILabel()
            empty.text = settings.language == .persian ? "ایموجی‌های پراستفاده اینجا می‌آیند" : "Frequently used emoji appear here"
            empty.textColor = KeyboardPalette.ink
            empty.font = .systemFont(ofSize: 14)
            empty.textAlignment = .center
            pin(empty, in: area)
        } else {
            let scroll = UIScrollView()
            scroll.showsHorizontalScrollIndicator = false
            if #available(iOS 26.0, *) {
                scroll.topEdgeEffect.isHidden = true
            }
            pin(scroll, in: area)
            let columns = UIStackView()
            columns.spacing = 1
            columns.translatesAutoresizingMaskIntoConstraints = false
            scroll.addSubview(columns)
            NSLayoutConstraint.activate([
                columns.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
                columns.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
                columns.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
                columns.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
                columns.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
            ])
            let rowsPerColumn = 4
            for start in stride(from: 0, to: glyphs.count, by: rowsPerColumn) {
                let column = UIStackView()
                column.axis = .vertical
                column.distribution = .fillEqually
                column.spacing = 1
                columns.addArrangedSubview(column)
                column.widthAnchor.constraint(equalToConstant: 42).isActive = true
                for index in start..<(start + rowsPerColumn) {
                    guard glyphs.indices.contains(index) else {
                        column.addArrangedSubview(UIView())
                        continue
                    }
                    let glyph = glyphs[index]
                    column.addArrangedSubview(emojiKey(emojiCategory == 0 ? glyph : emojiHistory.preferredGlyph(for: glyph)))
                }
            }
        }

        let bar = UIStackView()
        bar.spacing = settings.keySpacing
        bar.heightAnchor.constraint(equalToConstant: 36).isActive = true
        panel.addArrangedSubview(bar)
        let back = button(settings.language == .english ? "ABC" : "ابج") { [weak self] in
            self?.emojiOpen = false
            self?.symbolsOpen = false
            self?.moreSymbols = false
            self?.rebuildBody()
        }
        back.accessibilityLabel = "Return to letters"
        bar.addArrangedSubview(back)
        back.widthAnchor.constraint(equalToConstant: 40).isActive = true

        let categories = UIScrollView()
        categories.showsHorizontalScrollIndicator = false
        bar.addArrangedSubview(categories)
        let categoryKeys = UIStackView()
        categoryKeys.spacing = 3
        categoryKeys.translatesAutoresizingMaskIntoConstraints = false
        categories.addSubview(categoryKeys)
        NSLayoutConstraint.activate([
            categoryKeys.leadingAnchor.constraint(equalTo: categories.contentLayoutGuide.leadingAnchor),
            categoryKeys.trailingAnchor.constraint(equalTo: categories.contentLayoutGuide.trailingAnchor),
            categoryKeys.topAnchor.constraint(equalTo: categories.contentLayoutGuide.topAnchor),
            categoryKeys.bottomAnchor.constraint(equalTo: categories.contentLayoutGuide.bottomAnchor),
            categoryKeys.heightAnchor.constraint(equalTo: categories.frameLayoutGuide.heightAnchor)
        ])
        for (index, item) in KeyboardLayout.emoji.enumerated() {
            let key = iconButton(item.icon, label: item.title) { [weak self] in
                self?.emojiCategory = index
                self?.rebuildBody()
            }
            if index == emojiCategory { key.accessibilityTraits.insert(.selected) }
            key.restingColor = index == emojiCategory ? accentKeyColor : .clear
            if index != emojiCategory {
                key.tintColor = KeyboardPalette.readableInk(on: KeyboardPalette.background)
            }
            categoryKeys.addArrangedSubview(key)
            key.widthAnchor.constraint(equalToConstant: 28).isActive = true
        }
        let delete = makeDeleteKey()
        bar.addArrangedSubview(delete)
        delete.widthAnchor.constraint(equalToConstant: 40).isActive = true
    }

    private func emojiKey(_ glyph: String) -> KeyButton {
        let key = KeyButton(title: glyph, fontSize: 34, color: .clear)
        key.keyValue = glyph
        key.addAction(UIAction { [weak self, weak key] _ in
            guard let key else { return }
            self?.insertEmoji(key.keyValue)
        }, for: .touchUpInside)
        if !KeyboardLayout.skinToneVariants(for: glyph).isEmpty {
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(showEmojiSkinTones(_:)))
            key.addGestureRecognizer(hold)
            key.accessibilityCustomActions = [UIAccessibilityCustomAction(name: "Skin tones") { [weak self, weak key] _ in
                guard let self, let key else { return false }
                self.showEmojiSkinTones(for: key.keyValue, above: key)
                return true
            }]
        }
        return key
    }

    private func insertEmoji(_ glyph: String) {
        emojiTonePicker?.removeFromSuperview()
        emojiHistory.record(glyph)
        insert(glyph)
    }

    @objc private func showEmojiSkinTones(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let key = gesture.view as? KeyButton else { return }
        showEmojiSkinTones(for: key.keyValue, above: key)
    }

    private func showEmojiSkinTones(for glyph: String, above key: KeyButton) {
        emojiTonePicker?.removeFromSuperview()
        let variants = KeyboardLayout.skinToneVariants(for: glyph)
        guard !variants.isEmpty, body.bounds.width > 12 else { return }
        let buttons = variants.map { variant in
            button(variant, size: 32, color: .clear) { [weak self, weak key] in
                guard let self else { return }
                self.emojiHistory.setPreferredTone(variant)
                if self.emojiCategory != 0 {
                    key?.keyValue = variant
                    key?.setTitle(variant, for: .normal)
                    key?.accessibilityLabel = variant
                }
                self.insertEmoji(variant)
            }
        }
        let picker = UIStackView(arrangedSubviews: buttons)
        picker.distribution = .fillEqually
        picker.backgroundColor = KeyboardPalette.background
        picker.layer.cornerRadius = 12
        picker.layer.borderWidth = 1
        picker.layer.borderColor = accentKeyColor.resolvedColor(with: traitCollection).cgColor
        let width = min(body.bounds.width - 8, CGFloat(variants.count * 44))
        let anchor = key.convert(key.bounds, to: body)
        let x = min(max(4, anchor.midX - width / 2), body.bounds.width - width - 4)
        picker.frame = CGRect(x: x, y: max(0, anchor.minY - 48), width: width, height: 48)
        body.addSubview(picker)
        emojiTonePicker = picker
        UIAccessibility.post(notification: .layoutChanged, argument: picker.arrangedSubviews.first)
    }

    private func display(_ value: String) -> String {
        guard let first = value.unicodeScalars.first else { return value }
        return CharacterSet.nonBaseCharacters.contains(first) ? "◌" + value : value
    }

    private func refreshLetterLabels() {
        let useShift = shifted
        guard renderedShift != useShift || renderedCapsLock != capsLocked else { return }
        renderedShift = useShift
        renderedCapsLock = capsLocked
        let values = KeyboardLayout.letters(language: settings.language, shifted: useShift)
        for key in letters {
            guard values.indices.contains(key.letterRow), values[key.letterRow].indices.contains(key.letterColumn) else { continue }
            let value = values[key.letterRow][key.letterColumn]
            key.keyValue = value
            key.setTitle(display(value), for: .normal)
            key.accessibilityLabel = display(value)
        }
        shiftButton?.setImage(UIImage(systemName: capsLocked ? "capslock.fill" : (useShift ? "arrow.up.circle.fill" : "arrow.up")), for: .normal)
        shiftButton?.accessibilityValue = capsLocked ? "Caps lock" : (useShift ? "On" : "Off")
    }

    private func toggleShift() {
        if settings.language == .persian {
            persianShifted.toggle()
            rebuildBody()
            return
        }

        let now = Date.timeIntervalSinceReferenceDate
        if !capsLocked && now - lastShiftTap < 0.35 {
            capsLocked = true
            englishShiftOverride = nil
        } else if capsLocked {
            capsLocked = false
            englishShiftOverride = false
        } else {
            englishShiftOverride = !shifted
        }
        lastShiftTap = now
        refreshLetterLabels()
    }

    private func makeDeleteKey() -> KeyButton {
        let key = KeyButton(title: "", fontSize: 16, color: accentKeyColor)
        key.setImage(UIImage(systemName: "delete.left"), for: .normal)
        key.accessibilityLabel = "Delete"
        key.addTarget(self, action: #selector(startDelete), for: .touchDown)
        key.addTarget(self, action: #selector(stopDelete), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        // VoiceOver invokes a primary action rather than the normal touchDown sequence.
        key.addAction(UIAction { [weak self] _ in
            if UIAccessibility.isVoiceOverRunning { self?.deleteCharacter() }
        }, for: .primaryActionTriggered)
        return key
    }

    @objc private func startDelete() {
        stopDelete()
        if UIAccessibility.isVoiceOverRunning { return }
        deleteWhileHeld()
        let delay = Timer(timeInterval: 0.16, target: self, selector: #selector(beginDeleteRepeat(_:)), userInfo: nil, repeats: false)
        deleteTimer = delay
        RunLoop.main.add(delay, forMode: .common)
    }

    @objc private func beginDeleteRepeat(_ timer: Timer) {
        guard deleteTimer === timer else { return }
        deleteWhileHeld()
        scheduleDeleteRepeat()
    }

    private func scheduleDeleteRepeat() {
        deleteTimer?.invalidate()
        let interval = wordsDeletedDuringHold < 2 ? 1 / Double(settings.deleteCharactersPerSecond) : 0.10
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(repeatDelete(_:)), userInfo: nil, repeats: true)
        deleteTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func repeatDelete(_ timer: Timer) {
        guard deleteTimer === timer else { return }
        let deletingLetters = wordsDeletedDuringHold < 2
        deleteWhileHeld()
        if deletingLetters, wordsDeletedDuringHold >= 2 {
            scheduleDeleteRepeat()
        }
    }

    private func deleteWhileHeld() {
        let proxy = textDocumentProxy
        guard proxy.selectedText?.isEmpty != false,
              let context = proxy.documentContextBeforeInput, !context.isEmpty else {
            deleteCharacter()
            return
        }

        if wordsDeletedDuringHold < 2 {
            let endsWithWord = context.last.map(WordCompletion.isWordCharacter) == true
            deleteCharacter()
            if endsWithWord, proxy.documentContextBeforeInput?.last.map(WordCompletion.isWordCharacter) != true {
                wordsDeletedDuringHold += 1
            }
            return
        }

        var remaining = context[...]
        let batch = wordsDeletedDuringHold < 10 ? 1 : 2
        for _ in 0..<batch {
            while let last = remaining.last, !WordCompletion.isWordCharacter(last) {
                remaining = remaining.dropLast()
            }
            guard !remaining.isEmpty else { break }
            while let last = remaining.last, WordCompletion.isWordCharacter(last) {
                remaining = remaining.dropLast()
            }
            wordsDeletedDuringHold += 1
        }
        lastSpaceTap = nil
        typedWord = ""
        editingRestoredWord = false
        for _ in context[remaining.endIndex...] {
            proxy.deleteBackward()
        }
        finishDeletion()
    }

    private func deleteCharacter() {
        suggestionSpace = nil
        lastSpaceTap = nil
        if let correction = lastCorrection,
           textDocumentProxy.selectedText?.isEmpty != false,
           textDocumentProxy.documentContextBeforeInput?.hasSuffix(correction.inserted) == true {
            for _ in correction.inserted { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(correction.original)
            typedWord = correction.original
            editingRestoredWord = true
        } else {
            if completionPrefix == typedWord, !typedWord.isEmpty {
                typedWord.removeLast()
            } else {
                typedWord = ""
                editingRestoredWord = false
            }
            textDocumentProxy.deleteBackward()
        }
        finishDeletion()
    }

    private func finishDeletion() {
        lastCorrection = nil
        if settings.language == .english {
            englishShiftOverride = nil
            lastShiftTap = 0
            refreshLetterLabels()
        }
        updateSuggestions()
    }

    @objc private func stopDelete() {
        deleteTimer?.invalidate()
        deleteTimer = nil
        wordsDeletedDuringHold = 0
    }

    private func updateReturnKey() {
        guard let returnButton else { return }
        let label: String?
        switch textDocumentProxy.returnKeyType {
        case .go: label = "go"
        case .search: label = "search"
        case .send: label = "send"
        case .done: label = "done"
        case .next: label = "next"
        case .join: label = "join"
        default: label = nil
        }
        returnButton.setTitle(label, for: .normal)
        let icon = UIImage(systemName: "return", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))
        returnButton.setImage(label == nil ? icon : nil, for: .normal)
        returnButton.accessibilityLabel = label ?? (settings.language == .persian ? "ورود" : "Return")
    }

    private func buildSettingsPanel() {
        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = false
        scroll.showsVerticalScrollIndicator = true
        pin(scroll, in: body)
        let controls = UIStackView()
        controls.axis = .vertical
        controls.spacing = 10
        controls.alignment = .fill
        controls.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(controls)
        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 8),
            controls.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -8),
            controls.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 5),
            controls.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -8),
            controls.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -16)
        ])

        if colorsOpen {
            buildColorControls(in: controls)
            return
        }

        let colors = button("Key colors · RGB", color: accentKeyColor) { [weak self] in
            self?.colorsOpen = true
            self?.rebuildBody()
        }
        colors.heightAnchor.constraint(equalToConstant: 36).isActive = true
        controls.addArrangedSubview(colors)

        let title = UILabel()
        title.text = "Key size"
        title.font = .systemFont(ofSize: 17, weight: .semibold)
        title.textColor = KeyboardPalette.ink
        controls.addArrangedSubview(title)

        let presets = UISegmentedControl(items: ["Small · 38", "Normal · 52", "Large · 72"])
        controls.addArrangedSubview(sliderRow(title: "Height", value: settings.keyHeight, min: 30, max: 80) { [weak self, weak presets] v in
            guard let self else { return }
            self.settings.keyHeight = v
            presets?.selectedSegmentIndex = [CGFloat(38), 52, 72].firstIndex(of: v) ?? UISegmentedControl.noSegment
            self.settings.save()
            self.updateHeight()
        })
        if settings.keyHeight == 38 { presets.selectedSegmentIndex = 0 }
        else if settings.keyHeight == 52 { presets.selectedSegmentIndex = 1 }
        else if settings.keyHeight == 72 { presets.selectedSegmentIndex = 2 }
        presets.accessibilityLabel = "Key height presets"
        presets.addAction(UIAction { [weak self, weak presets] _ in
            guard let self, let presets, (0...2).contains(presets.selectedSegmentIndex) else { return }
            self.settings.keyHeight = [CGFloat(38), 52, 72][presets.selectedSegmentIndex]
            self.settings.save()
            self.rebuildBody()
        }, for: .valueChanged)
        controls.addArrangedSubview(presets)
        controls.addArrangedSubview(sliderRow(title: "Letter size", value: settings.fontSize, min: 14, max: 30) { [weak self] v in
            self?.settings.fontSize = v; self?.settings.save()
        })
        controls.addArrangedSubview(sliderRow(title: "Key spacing", value: settings.keySpacing, min: 2, max: 8) { [weak self] v in
            self?.settings.keySpacing = v
            self?.settings.save()
            self?.updateHeight()
        })
        let deleteSpeedRange = KeyboardSettings.deleteSpeedRange
        controls.addArrangedSubview(sliderRow(title: "Backspace speed", value: settings.deleteCharactersPerSecond,
                                              min: Float(deleteSpeedRange.lowerBound), max: Float(deleteSpeedRange.upperBound),
                                              unit: " chars/s") { [weak self] value in
            self?.settings.deleteCharactersPerSecond = value
            self?.settings.save()
        })
        controls.addArrangedSubview(switchRow(title: "Number row", enabled: settings.showNumbers) { [weak self] enabled in
            self?.settings.showNumbers = enabled
            self?.settings.save()
            self?.updateHeight()
        })
        controls.addArrangedSubview(switchRow(title: "Persian digits in FA", enabled: settings.persianDigits) { [weak self] enabled in
            self?.settings.persianDigits = enabled
            self?.settings.save()
        })
        controls.addArrangedSubview(switchRow(title: "Auto-correction", enabled: settings.autocorrect) { [weak self] enabled in
            self?.settings.autocorrect = enabled
            self?.settings.save()
        })
        let reset = button("Reset size settings", color: accentKeyColor) { [weak self] in
            guard let self else { return }
            let defaults = KeyboardSettings()
            self.settings.keyHeight = defaults.keyHeight
            self.settings.fontSize = defaults.fontSize
            self.settings.keySpacing = defaults.keySpacing
            self.settings.showNumbers = defaults.showNumbers
            self.settings.persianDigits = defaults.persianDigits
            self.settings.save()
            self.rebuildBody()
        }
        reset.heightAnchor.constraint(equalToConstant: 38).isActive = true
        controls.addArrangedSubview(reset)
        let privacy = UILabel()
        privacy.text = "Saved on this device. Height is reduced in compact landscape if needed."
        privacy.numberOfLines = 0
        privacy.font = .systemFont(ofSize: 12)
        privacy.textColor = KeyboardPalette.ink
        controls.addArrangedSubview(privacy)
    }

    private func buildColorControls(in controls: UIStackView) {
        let back = button("Back to keyboard settings") { [weak self] in
            self?.colorsOpen = false
            self?.rebuildBody()
        }
        back.heightAnchor.constraint(equalToConstant: 34).isActive = true
        controls.addArrangedSubview(back)

        let picker = UISegmentedControl(items: ["Letters", "Accent"])
        picker.selectedSegmentIndex = editsAccentColor ? 1 : 0
        picker.accessibilityLabel = "Keys to recolor"
        picker.addAction(UIAction { [weak self, weak picker] _ in
            guard let self, let picker else { return }
            self.editsAccentColor = picker.selectedSegmentIndex == 1
            self.rebuildBody()
        }, for: .valueChanged)
        controls.addArrangedSubview(picker)

        let colorSetting: WritableKeyPath<KeyboardSettings, KeyColor?> =
            editsAccentColor ? \.accentColor : \.letterColor
        let current = editsAccentColor ? accentKeyColor : letterKeyColor
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        current.resolvedColor(with: traitCollection).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let rgb = (Int((red * 255).rounded()) << 16) | (Int((green * 255).rounded()) << 8) | Int((blue * 255).rounded())
        var selection = settings[keyPath: colorSetting] ?? KeyColor(rgb: rgb)
        let preview = KeyButton(title: selection.hex, fontSize: 16, color: selection.color)
        preview.isUserInteractionEnabled = false
        preview.accessibilityLabel = "Color preview"
        preview.accessibilityValue = selection.hex
        preview.heightAnchor.constraint(equalToConstant: 36).isActive = true
        controls.addArrangedSubview(preview)

        let channels: [(String, WritableKeyPath<KeyColor, Int>)] = [
            ("Red", \.red), ("Green", \.green), ("Blue", \.blue)
        ]
        for (name, channel) in channels {
            controls.addArrangedSubview(sliderRow(title: name, value: CGFloat(selection[keyPath: channel]),
                                                  min: 0, max: 255, unit: "") { [weak self, weak preview] value in
                guard let self else { return }
                selection[keyPath: channel] = Int(value)
                self.settings[keyPath: colorSetting] = selection
                self.settings.save()
                self.refreshToolbarColors()
                preview?.setTitle(selection.hex, for: .normal)
                preview?.accessibilityValue = selection.hex
                preview?.restingColor = selection.color
            })
        }
        let reset = button("Reset selected color") { [weak self] in
            guard let self else { return }
            self.settings[keyPath: colorSetting] = nil
            self.settings.save()
            self.refreshToolbarColors()
            self.rebuildBody()
        }
        reset.heightAnchor.constraint(equalToConstant: 34).isActive = true
        controls.addArrangedSubview(reset)
    }

    private func sliderRow(title: String, value: CGFloat, min low: Float, max high: Float, unit: String = " pt",
                           change: @escaping (CGFloat) -> Void) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        let header = UIStackView()
        header.axis = .horizontal
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 14)
        label.textColor = KeyboardPalette.ink
        let indicator = UILabel()
        indicator.text = "\(Int(value.rounded()))\(unit)"
        indicator.textColor = KeyboardPalette.ink
        indicator.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        header.addArrangedSubview(label)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(indicator)
        stack.addArrangedSubview(header)
        let slider = UISlider()
        slider.minimumValue = low
        slider.maximumValue = high
        slider.value = Float(value)
        slider.minimumTrackTintColor = settings.accentColor?.color ?? KeyboardPalette.accent
        slider.accessibilityLabel = title
        slider.addAction(UIAction { [weak slider, weak indicator] _ in
            guard let slider else { return }
            let rounded = CGFloat(slider.value.rounded())
            indicator?.text = "\(Int(rounded))\(unit)"
            change(rounded)
        }, for: .valueChanged)
        stack.addArrangedSubview(slider)
        return stack
    }

    private func switchRow(title: String, enabled: Bool, change: @escaping (Bool) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        let label = UILabel()
        label.text = title
        label.textColor = KeyboardPalette.ink
        label.font = .systemFont(ofSize: 14)
        let toggle = UISwitch()
        toggle.isOn = enabled
        toggle.onTintColor = settings.accentColor?.color ?? KeyboardPalette.accent
        toggle.accessibilityLabel = title
        toggle.addAction(UIAction { [weak toggle] _ in
            if let toggle { change(toggle.isOn) }
        }, for: .valueChanged)
        row.addArrangedSubview(label)
        row.addArrangedSubview(UIView())
        row.addArrangedSubview(toggle)
        return row
    }
}
