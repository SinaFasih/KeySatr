import UIKit

enum KeyboardLanguage: String {
    case english, persian
    var title: String { self == .english ? "EN" : "FA" }
}

struct KeyColor {
    var red: Int
    var green: Int
    var blue: Int

    init(rgb: Int) {
        red = (rgb >> 16) & 255
        green = (rgb >> 8) & 255
        blue = rgb & 255
    }

    var rgb: Int { (red << 16) | (green << 8) | blue }
    var hex: String { String(format: "#%06X", rgb) }
    var color: UIColor {
        UIColor(red: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }
}

struct KeyboardSettings {
    var keyHeight: CGFloat = 52
    var fontSize: CGFloat = 23
    var keySpacing: CGFloat = 4
    var showNumbers = true
    var persianDigits = true
    var language: KeyboardLanguage = .english
    var letterColor: KeyColor?
    var accentColor: KeyColor?
    var autocorrect = true
    static let deleteSpeedRange: ClosedRange<CGFloat> = 6...45
    var deleteCharactersPerSecond: CGFloat = 1 / 0.035

    private static let prefix = "numberrow.settings."
    static func load(from defaults: UserDefaults = .standard) -> Self {
        var s = Self()
        func number(_ key: String, fallback: CGFloat, min low: CGFloat, max high: CGFloat) -> CGFloat {
            guard let value = defaults.object(forKey: prefix + key) as? NSNumber else { return fallback }
            let n = CGFloat(value.doubleValue)
            return n.isFinite ? Swift.min(high, Swift.max(low, n)) : fallback
        }
        s.keyHeight = number("height", fallback: 52, min: 30, max: 80)
        s.fontSize = number("font", fallback: s.fontSize, min: 14, max: 30)
        s.keySpacing = number("spacing", fallback: 4, min: 2, max: 8)
        s.deleteCharactersPerSecond = number("deleteCharactersPerSecond", fallback: s.deleteCharactersPerSecond,
                                             min: deleteSpeedRange.lowerBound, max: deleteSpeedRange.upperBound)
        s.showNumbers = defaults.object(forKey: prefix + "numbers") as? Bool ?? true
        s.persianDigits = defaults.object(forKey: prefix + "persianDigits") as? Bool ?? true
        s.autocorrect = defaults.object(forKey: prefix + "autocorrect") as? Bool ?? true
        s.language = KeyboardLanguage(rawValue: defaults.string(forKey: prefix + "language") ?? "") ?? .english
        func keyColor(_ key: String) -> KeyColor? {
            guard let value = defaults.object(forKey: prefix + key) as? Int,
                  (0...0xFFFFFF).contains(value) else { return nil }
            return KeyColor(rgb: value)
        }
        s.letterColor = keyColor("letterColor")
        s.accentColor = keyColor("accentColor")
        return s
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(Double(keyHeight), forKey: Self.prefix + "height")
        defaults.set(Double(fontSize), forKey: Self.prefix + "font")
        defaults.set(Double(keySpacing), forKey: Self.prefix + "spacing")
        defaults.set(Double(deleteCharactersPerSecond), forKey: Self.prefix + "deleteCharactersPerSecond")
        defaults.set(showNumbers, forKey: Self.prefix + "numbers")
        defaults.set(persianDigits, forKey: Self.prefix + "persianDigits")
        defaults.set(autocorrect, forKey: Self.prefix + "autocorrect")
        defaults.set(language.rawValue, forKey: Self.prefix + "language")
        defaults.set(letterColor?.rgb, forKey: Self.prefix + "letterColor")
        defaults.set(accentColor?.rgb, forKey: Self.prefix + "accentColor")
    }
}

struct KeyboardLayout {
    static let english = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    // Rows are in physical, left-to-right order, independent of the host text direction.
    static let persian = ["ضصقفغعهخحجچ", "شسیبلاتنمکگ", "ظطژزرذدپوث"]
    static let persianShift = [
        ["ْ", "ٌ", "ٍ", "ً", "ُ", "ِ", "َ", "ّ", "]", "[", "}", "{"],
        ["و", "ؤ", "ئ", "ي", "إ", "ا", "آ", "أ", "ـ", "«", "»"],
        ["ك", "ء", "ة", "ۀ", "÷", "×", "؛", "،", "؟"]
    ]
    static func symbols(language: KeyboardLanguage, more: Bool) -> [[String]] {
        let rows: [String]
        switch (language, more) {
        case (.english, false): rows = ["≥≤≠±−%÷×=+", "-/:;()$&@\"",
                                        ".,?!'"]
        case (.persian, false): rows = ["≥≤≠±−٪÷×=+", "-/:؛()$@«»",
                                        ".،؟!,"]
        case (.english, true): rows = ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"]
        case (.persian, true): rows = ["[]{}#٪^*+=", "_\\|~<>€£¥•", ".،؟!،"]
        }
        return rows.map { $0.map(String.init) }
    }

    static let emoji: [(title: String, icon: String, glyphs: String)] = [
        ("Recent", "clock", ""),
        ("Smileys", "face.smiling", "😀 😃 😄 😁 😆 😅 😂 🤣 🥲 ☺️ 😊 😇 🙂 🙃 🫠 😉 😌 😍 🥰 😘 😗 😙 😚 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🫢 🫣 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🫥 😶‍🌫️ 😏 😒 🙄 😬 😮‍💨 🤥 🫨 🙂‍↔️ 🙂‍↕️ 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 🥶 🥴 😵 😵‍💫 🤯 🤠 🥳 🥸 😎 🤓 🧐 😕 🫤 😟 🙁 ☹️ 😮 😯 😲 😳 🥺 🥹 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 😩 😫 🥱 😤 😡 😠 🤬 😈 👿 💀 ☠️ 💩 🤡 👹 👺 👻 👽 👾 🤖 😺 😸 😹 😻 😼 😽 🙀 😿 😾"),
        ("People", "hand.raised", "👋 🤚 🖐️ ✋ 🖖 🫱 🫲 🫳 🫴 🫷 🫸 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 🖕 👇 ☝️ 🫵 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 🫶 👐 🤲 🤝 🙏 ✍️ 💅 🤳 💪 🦾 🦿 🦵 🦶 👂 🦻 👃 🧠 🫀 🫁 🦷 🦴 👀 👁️ 👅 👄 🫦 💋 👶 🧒 👦 👧 🧑 👱 👨 🧔 👩 🧓 👴 👵 🙍 🙎 🙅 🙆 💁 🙋 🧏 🙇 🤦 🤷 👮 🕵️ 💂 🥷 👷 🫅 🤴 👸 👰 🤵 🤰 🫃 🫄 🤱 👼 🎅 🤶 🦸 🦹 🧙 🧚 🧛 🧜 🧝 🧞 🧟 💆 💇 🚶 🧍 🧎 🏃 💃 🕺 🕴️ 👯 🧖 🧗 🧘 🫂 👤 👥 👣 🧑‍💻 👩‍💻 👨‍💻 🧑‍⚕️ 👩‍⚕️ 👨‍⚕️ 🧑‍🎓 👩‍🎓 👨‍🎓 🧑‍🍳 👩‍🍳 👨‍🍳 👨‍👩‍👧 👩‍👩‍👧 👨‍👨‍👦"),
        ("Nature", "leaf", "🐶 🐕 🦮 🐕‍🦺 🐩 🐺 🦊 🦝 🐱 🐈 🐈‍⬛ 🦁 🐯 🐅 🐆 🐴 🫏 🐎 🦄 🦓 🦌 🦬 🐮 🐂 🐄 🐷 🐖 🐗 🐽 🐏 🐑 🐐 🐪 🐫 🦙 🦒 🐘 🦣 🦏 🦛 🐭 🐁 🐀 🐹 🐰 🐇 🐿️ 🦫 🦔 🦇 🐻 🐻‍❄️ 🐨 🐼 🦥 🦦 🦨 🦘 🦡 🐾 🦃 🐔 🐓 🐣 🐤 🐥 🐦 🐧 🕊️ 🦅 🦆 🦢 🦉 🦩 🦚 🦜 🐸 🐊 🐢 🦎 🐍 🐉 🦕 🦖 🐳 🐋 🐬 🦭 🐟 🐠 🐡 🦈 🐙 🐚 🪸 🪼 🐌 🦋 🐛 🐜 🐝 🪲 🐞 🦗 🕷️ 🕸️ 🦂 🦟 🪰 🪱 🦠 💐 🌸 💮 🪷 🏵️ 🌹 🥀 🌺 🌻 🌼 🌷 🪻 🌱 🪴 🌲 🌳 🌴 🌵 🌾 🌿 ☘️ 🍀 🍁 🍂 🍃 🍄"),
        ("Food", "fork.knife", "🍇 🍈 🍉 🍊 🍋 🍌 🍍 🥭 🍎 🍏 🍐 🍑 🍒 🍓 🫐 🥝 🍅 🫒 🥥 🥑 🍆 🥔 🥕 🌽 🌶️ 🫑 🥒 🥬 🥦 🧄 🧅 🥜 🫘 🌰 🫚 🥐 🍞 🥖 🫓 🥨 🥯 🥞 🧇 🧀 🍖 🍗 🥩 🥓 🍔 🍟 🍕 🌭 🥪 🌮 🌯 🫔 🥙 🧆 🥚 🍳 🥘 🍲 🫕 🥣 🥗 🍿 🧂 🥫 🍱 🍘 🍙 🍚 🍛 🍜 🍝 🍠 🍢 🍣 🍤 🍥 🥮 🍡 🥟 🥠 🥡 🦀 🦞 🦐 🦑 🦪 🍦 🍧 🍨 🍩 🍪 🎂 🍰 🧁 🥧 🍫 🍬 🍭 🍮 🍯 🍼 🥛 ☕️ 🫖 🍵 🍶 🍾 🍷 🍸 🍹 🍺 🍻 🥂 🥃 🫗 🥤 🧋 🧃 🧉 🧊 🥢 🍽️ 🍴 🥄"),
        ("Activities", "soccerball", "⚽️ 🏀 🏈 ⚾️ 🥎 🎾 🏐 🏉 🥏 🎱 🪀 🏓 🏸 🏒 🏑 🥍 🏏 🪃 🥅 ⛳️ 🪁 🏹 🎣 🤿 🥊 🥋 🎽 🛹 🛼 🛷 ⛸️ 🥌 🎿 ⛷️ 🏂 🪂 🏋️ 🤼 🤸 ⛹️ 🤺 🤾 🏌️ 🏇 🏄 🚣 🏊 🤽 🚴 🚵 🤹 🏆 🥇 🥈 🥉 🏅 🎖️ 🎯 🎮 🕹️ 🎲 🧩 ♟️ 🎭 🎨 🎬 🎤 🎧 🎼 🎹 🥁 🪘 🎷 🎺 🎸 🪕 🎻 🎪 🎟️ 🎫"),
        ("Travel", "car", "🚗 🚕 🚙 🚌 🚎 🏎️ 🚓 🚑 🚒 🚐 🛻 🚚 🚛 🚜 🏍️ 🛵 🚲 🛴 🛺 🚨 🚔 🚍 🚘 🚖 🚡 🚠 🚟 🚃 🚋 🚞 🚝 🚄 🚅 🚈 🚂 🚆 🚇 🚊 🚉 ✈️ 🛫 🛬 🛩️ 💺 🛰️ 🚀 🛸 🚁 🛶 ⛵️ 🚤 🛥️ 🛳️ ⛴️ 🚢 ⚓️ 🛟 ⛽️ 🚧 🚦 🚥 🚏 🗺️ 🗿 🗽 🗼 🏰 🏯 🏟️ 🎡 🎢 🎠 ⛲️ ⛱️ 🏖️ 🏝️ 🏜️ 🌋 ⛰️ 🏔️ 🗻 🏕️ ⛺️ 🛖 🏠 🏡 🏘️ 🏚️ 🏗️ 🏭 🏢 🏬 🏣 🏤 🏥 🏦 🏨 🏪 🏫 🏩 💒 🏛️ ⛪️ 🕌 🕍 🛕 🕋 ⛩️ 🛤️ 🛣️ 🗾 🎑 🏞️ 🌅 🌄 🌠 🎇 🎆 🌇 🌆 🏙️ 🌃 🌌 🌉 🌁 🌍 🌎 🌏 🌙 ☀️ 🌤️ ⛅️ ☁️ 🌧️ ⛈️ 🌨️ ❄️ 🌈"),
        ("Objects", "lightbulb", "⌚️ 📱 📲 💻 ⌨️ 🖥️ 🖨️ 🖱️ 🖲️ 🕹️ 🗜️ 💽 💾 💿 📀 📼 📷 📸 📹 🎥 📽️ 📞 ☎️ 📟 📠 📺 📻 🎙️ 🎚️ 🎛️ 🧭 ⏱️ ⏲️ ⏰ 🕰️ ⌛️ ⏳ 📡 🔋 🪫 🔌 💡 🔦 🕯️ 🪔 🧯 🛢️ 💸 💵 💴 💶 💷 🪙 💰 💳 💎 ⚖️ 🪜 🧰 🪛 🔧 🔨 ⚒️ 🛠️ ⛏️ 🪚 🔩 ⚙️ 🧱 ⛓️ 🧲 🧪 🧫 🧬 🔬 🔭 📚 📖 🔖 📓 📔 📒 📕 📗 📘 📙 📝 ✏️ 🖊️ 🖋️ ✒️ 🖌️ 🖍️ 📏 📐 ✂️ 📎 🖇️ 📌 📍 🧷 📦 ✉️ 📧 📨 📩 📤 📥 📮 🗳️ 🗃️ 📁 📂 🗂️ 🗄️ 🗑️ 🔒 🔓 🔐 🔑 🗝️ 🔔 🔕 🛒 🛍️ 🎁 🎈 🎉 🎊 🪅 🪩 🪄 🪞 🪑 🛋️ 🛏️ 🚪 🪟 🧸 🪆 🧴 🧹 🧺 🧻 🪠 🪣 🧼 🫧 🪥 🪒 🧽 🩹 🩺 💊 💉 🩻"),
        ("Symbols", "heart", "❤️ 🩷 🧡 💛 💚 💙 🩵 💜 🤎 🖤 🩶 🤍 💔 ❤️‍🔥 ❤️‍🩹 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 ☮️ ✝️ ☪️ 🕉️ ☸️ ✡️ 🔯 🕎 ☯️ ☦️ 🛐 ⛎ ♈️ ♉️ ♊️ ♋️ ♌️ ♍️ ♎️ ♏️ ♐️ ♑️ ♒️ ♓️ 🆔 ⚛️ 🉑 ☢️ ☣️ 📴 📳 🈶 🈚️ 🈸 🈺 🈷️ ✴️ 🆚 💮 🉐 ㊙️ ㊗️ 🈴 🈵 🈹 🈲 🅰️ 🅱️ 🆎 🆑 🅾️ 🆘 ❌ ⭕️ 🛑 ⛔️ 📛 🚫 💯 💢 ♨️ 🚷 🚯 🚳 🚱 🔞 📵 🚭 ❗️ ❕ ❓ ❔ ‼️ ⁉️ 🔅 🔆 ⚠️ 🚸 🔱 ⚜️ 🔰 ♻️ ✅ 🈯️ 💹 ❇️ ✳️ ❎ 🌐 💠 Ⓜ️ 🌀 💤 🏧 🚾 ♿️ 🅿️ 🛗 🈳 🈂️ 🛂 🛃 🛄 🛅 🚹 🚺 🚼 ⚧️ 🚻 🚮 🎦 📶 🈁 🔣 ℹ️ 🔤 🔡 🔠 🆖 🆗 🆙 🆒 🆕 🆓 0️⃣ 1️⃣ 2️⃣ 3️⃣ 4️⃣ 5️⃣ 6️⃣ 7️⃣ 8️⃣ 9️⃣ 🔟 🔢 ⏏️ ▶️ ⏸️ ⏯️ ⏹️ ⏺️ ⏭️ ⏮️ ⏩ ⏪ 🔀 🔁 🔂 ◀️ 🔼 🔽 ➡️ ⬅️ ⬆️ ⬇️ ↗️ ↘️ ↙️ ↖️ ↕️ ↔️ ↪️ ↩️ ⤴️ ⤵️ 🔃 🔄 🔚 🔙 🔛 🔝 🔜 ➕ ➖ ➗ ✖️ 🟰 ♾️ ✔️ ☑️ 🔘 🔴 🟠 🟡 🟢 🔵 🟣 🟤 ⚫️ ⚪️ 🔺 🔻 🔷 🔶 🔹 🔸 ▪️ ▫️ ◾️ ◽️ ◼️ ◻️ 🟥 🟧 🟨 🟩 🟦 🟪 🟫 ⬛️ ⬜️ 🔳 🔲"),
        ("Flags", "flag", "🏁 🚩 🎌 🏴 🏳️ 🏳️‍🌈 🏳️‍⚧️ 🏴‍☠️ 🇺🇳")
    ]

    static let countryFlags: [String] = Locale.Region.isoRegions.compactMap { region in
        let letters = region.identifier.utf8
        guard letters.count == 2, letters.allSatisfy({ (65...90).contains($0) }) else { return nil }
        return String(String.UnicodeScalarView(letters.compactMap { UnicodeScalar(0x1F1E6 + Int($0) - 65) }))
    }.sorted()

    private static let skinToneBases = Set("👋 🤚 🖐 ✋ 🖖 🫱 🫲 🫳 🫴 🫷 🫸 👌 🤌 🤏 ✌ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 🖕 👇 ☝ 🫵 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 🫶 👐 🤲 🤝 🙏 ✍ 💅 🤳 💪 🦵 🦶 👂 🦻 👃 👶 🧒 👦 👧 🧑 👱 👨 🧔 👩 🧓 👴 👵 🙍 🙎 🙅 🙆 💁 🙋 🧏 🙇 🤦 🤷 👮 🕵 💂 🥷 👷 🫅 🤴 👸 👰 🤵 🤰 🫃 🫄 🤱 👼 🎅 🤶 🦸 🦹 🧙 🧚 🧛 🧜 🧝 💆 💇 🚶 🧍 🧎 🏃 💃 🕺 🕴 🧖 🧗 🧘 🏂 🏋 🤸 ⛹ 🤾 🏌 🏇 🏄 🚣 🏊 🤽 🚴 🚵 🤹".split(separator: " "))

    static func skinToneVariants(for emoji: String) -> [String] {
        guard let base = emoji.unicodeScalars.first,
              skinToneBases.contains(Substring(String(base))) else { return [] }
        let suffix = emoji.unicodeScalars.dropFirst().drop(while: {
            $0.value == 0xFE0F || (0x1F3FB...0x1F3FF).contains($0.value)
        })
        // Family and other multi-person sequences need their own Unicode variants.
        guard !suffix.contains(where: { skinToneBases.contains(Substring(String($0))) }) else { return [] }
        let ending = String(String.UnicodeScalarView(suffix))
        let neutralBase = base.properties.isEmojiPresentation || !ending.isEmpty ? String(base) : String(base) + "\u{FE0F}"
        return [neutralBase + ending] + (0x1F3FB...0x1F3FF).compactMap {
            UnicodeScalar($0).map { String(base) + String($0) + ending }
        }
    }
    static func numbers(language: KeyboardLanguage, localized: Bool) -> [String] {
        (language == .persian && localized ? "۱۲۳۴۵۶۷۸۹۰" : "1234567890").map(String.init)
    }
    static func letters(language: KeyboardLanguage, shifted: Bool) -> [[String]] {
        let rows: [String]
        switch language {
        case .english: rows = shifted ? english.map { $0.uppercased() } : english
        case .persian:
            if shifted { return persianShift }
            rows = persian
        }
        return rows.map { $0.map(String.init) }
    }
}

struct EmojiHistory {
    private struct Use: Codable {
        var count: Int
        var lastUsed: Date
    }

    private let defaults: UserDefaults
    private let storageKey = "numberrow.emoji-history"
    private var uses: [String: Use] = [:]
    private let toneStorageKey = "numberrow.emoji-skin-tones"
    private var preferredTones: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        preferredTones = defaults.dictionary(forKey: toneStorageKey) as? [String: String] ?? [:]
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([String: Use].self, from: data) {
            uses = saved
        }
    }

    var recent: [String] {
        uses.sorted { lhs, rhs in
            if lhs.value.count != rhs.value.count { return lhs.value.count > rhs.value.count }
            if lhs.value.lastUsed != rhs.value.lastUsed { return lhs.value.lastUsed > rhs.value.lastUsed }
            return lhs.key < rhs.key
        }.map(\.key)
    }

    func preferredGlyph(for glyph: String) -> String {
        guard let base = KeyboardLayout.skinToneVariants(for: glyph).first else { return glyph }
        return preferredTones[base] ?? glyph
    }

    mutating func setPreferredTone(_ glyph: String) {
        guard let base = KeyboardLayout.skinToneVariants(for: glyph).first else { return }
        preferredTones[base] = glyph
        defaults.set(preferredTones, forKey: toneStorageKey)
    }

    mutating func record(_ glyph: String) {
        uses[glyph] = Use(count: min((uses[glyph]?.count ?? 0) + 1, 10_000), lastUsed: Date())
        if uses.count > 72 { uses.removeValue(forKey: recent.last ?? "") }
        if let data = try? JSONEncoder().encode(uses) { defaults.set(data, forKey: storageKey) }
    }
}

struct WordCompletion {
    private struct LearnedWord: Codable {
        var text: String
        var count: Int
        var confirmed: Bool?
    }

    private static let limit = 500
    private static let storageKey = "numberrow.learned-words."
    private static let contextStorageKey = "numberrow.learned-context."
    private let defaults: UserDefaults
    private var learned: [KeyboardLanguage: [String: LearnedWord]] = [:]

    private var learnedContext: [KeyboardLanguage: [String: [String: LearnedWord]]] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        for language in [KeyboardLanguage.english, .persian] {
            if let data = defaults.data(forKey: Self.storageKey + language.rawValue),
               let words = try? JSONDecoder().decode([String: LearnedWord].self, from: data) {
                learned[language] = words
            }
            if let data = defaults.data(forKey: Self.contextStorageKey + language.rawValue) {
                learnedContext[language] = try? JSONDecoder().decode([String: [String: LearnedWord]].self, from: data)
            }
        }
        removeLegacyPersianTypo()
    }

    private mutating func removeLegacyPersianTypo() {
        let migration = "numberrow.migration.remove-persian-typo"
        guard !defaults.bool(forKey: migration) else { return }
        let typo = "چزا"
        if var words = learned[.persian], words.removeValue(forKey: typo) != nil {
            learned[.persian] = words
            if let data = try? JSONEncoder().encode(words) {
                defaults.set(data, forKey: Self.storageKey + KeyboardLanguage.persian.rawValue)
            }
        }
        if let contexts = learnedContext[.persian] {
            var cleaned: [String: [String: LearnedWord]] = [:]
            for (context, words) in contexts where !context.split(separator: " ").contains(Substring(typo)) {
                let remaining = words.filter { $0.key != typo }
                if !remaining.isEmpty { cleaned[context] = remaining }
            }
            learnedContext[.persian] = cleaned
            if let data = try? JSONEncoder().encode(cleaned) {
                defaults.set(data, forKey: Self.contextStorageKey + KeyboardLanguage.persian.rawValue)
            }
        }
        defaults.set(true, forKey: migration)
    }


    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.unicodeScalars.allSatisfy {
            $0.value == 0x200C || CharacterSet.nonBaseCharacters.contains($0)
        }
    }

    static func prefix(in context: String?) -> String {
        guard let context else { return "" }
        return String(context.reversed().prefix(while: isWordCharacter).reversed())
    }

    private static func persianSpelling(_ word: String) -> String {
        word
            .replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ى", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
    }

    private static func normalize(_ word: String) -> String {
        persianSpelling(word.lowercased())
            .unicodeScalars.filter {
                $0.value != 0x200C && $0.value != 0x0640 && !(0x064B...0x065F).contains($0.value)
            }.reduce(into: "") { $0.unicodeScalars.append($1) }
            .precomposedStringWithCanonicalMapping
    }

    static func precedingWords(in context: String?, excluding prefix: String) -> [String] {
        guard let context, context.hasSuffix(prefix) else { return [] }
        var remaining = context.dropLast(prefix.count)
        var words: [String] = []
        for _ in 0..<3 {
            while let last = remaining.last, last == " " || last == "\t" {
                remaining = remaining.dropLast()
            }
            let word = String(remaining.reversed().prefix(while: isWordCharacter).reversed())
            guard !word.isEmpty else { break }
            words.append(normalize(word))
            remaining = remaining.dropLast(word.count)
        }
        return Array(words.reversed())
    }

    private static func contextKeys(_ preceding: [String]) -> [String] {
        if preceding.isEmpty { return [""] }
        return (1...min(3, preceding.count)).reversed().map { preceding.suffix($0).joined(separator: " ") }
    }

    mutating func record(_ word: String, language: KeyboardLanguage, confirmed: Bool = false, preceding: [String] = []) {
        guard (2...32).contains(word.count) else { return }
        let key = Self.normalize(word)
        guard !key.isEmpty, key.unicodeScalars.allSatisfy({ scalar in
            switch language {
            case .english: return (97...122).contains(scalar.value)
            case .persian: return (0x0600...0x06FF).contains(scalar.value) && CharacterSet.letters.contains(scalar)
            }
        }) else { return }

        var words = learned[language, default: [:]]
        if words[key] == nil, words.count >= Self.limit,
           let leastUsed = words.min(by: { $0.value.count < $1.value.count }) {
            words.removeValue(forKey: leastUsed.key)
        }
        let count = min(max((words[key]?.count ?? 0) + 1, confirmed ? 2 : 1), 1000)
        let spelling = language == .english ? key : word
        words[key] = LearnedWord(text: spelling, count: count, confirmed: confirmed || words[key]?.confirmed == true)
        learned[language] = words
        if let data = try? JSONEncoder().encode(words) {
            defaults.set(data, forKey: Self.storageKey + language.rawValue)
        }
        recordContext(LearnedWord(text: spelling, count: count, confirmed: nil), key: key, language: language, preceding: preceding)
    }

    private mutating func recordContext(_ word: LearnedWord, key: String, language: KeyboardLanguage,
                                        preceding: [String]) {
        var contexts = learnedContext[language, default: [:]]
        for context in Self.contextKeys(preceding) {
            if contexts[context] == nil, contexts.count >= 256,
               let weakest = contexts.min(by: {
                   ($0.value.values.map(\.count).max() ?? 0) < ($1.value.values.map(\.count).max() ?? 0)
               })?.key {
                contexts.removeValue(forKey: weakest)
            }
            var words = contexts[context, default: [:]]
            if words[key] == nil, words.count >= 8,
               let weakest = words.min(by: { $0.value.count < $1.value.count })?.key {
                words.removeValue(forKey: weakest)
            }
            let count = min((words[key]?.count ?? 0) + 1, 1000)
            words[key] = LearnedWord(text: word.text, count: count, confirmed: nil)
            contexts[context] = words
        }
        learnedContext[language] = contexts
        if let data = try? JSONEncoder().encode(contexts) {
            defaults.set(data, forKey: Self.contextStorageKey + language.rawValue)
        }
    }

    func suggestions(for prefix: String, language: KeyboardLanguage, autocorrect: Bool = false,
                     includeDictionary: Bool = true, preceding: [String] = []) -> [String] {
        let normalizedPrefix = Self.normalize(prefix)
        guard !normalizedPrefix.isEmpty || !preceding.isEmpty else { return [] }
        var seen = Set<String>()
        var results = [String]()
        if !normalizedPrefix.isEmpty, autocorrect, let correction = commonTypingCorrection(for: prefix, language: language) {
            seen.insert(Self.normalize(correction))
            results.append(correction)
        }
        for context in Self.contextKeys(preceding) {
            let matches = learnedContext[language]?[context] ?? [:]
            let ranked = matches.filter {
                $0.value.count >= 2 && $0.key != normalizedPrefix && $0.key.hasPrefix(normalizedPrefix)
            }.sorted {
                $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count
            }
            for (key, word) in ranked where results.count < 3 && seen.insert(key).inserted {
                results.append(word.text)
            }
        }
        if normalizedPrefix.isEmpty { return results }
        let personal = learned[language, default: [:]]
            .filter { $0.value.count >= 2 && $0.key != normalizedPrefix && $0.key.hasPrefix(normalizedPrefix) }
            .sorted {
                if $0.value.count != $1.value.count { return $0.value.count > $1.value.count }
                return $0.key < $1.key
            }
        for (key, word) in personal.prefix(3) where results.count < 3 && seen.insert(key).inserted {
            results.append(word.text)
        }
        let dictionary = includeDictionary ? Self.dictionary(for: language) : nil
        if results.count < 3, autocorrect, let dictionary, !dictionary.hasCompletion(prefix: normalizedPrefix),
           let correction = correction(for: prefix, language: language),
           seen.insert(Self.normalize(correction)).inserted {
            results.append(correction)
        }
        let lexicon = language == .english ? Self.english : Self.persian
        for entry in lexicon {
            if results.count == 3 { break }
            guard entry.key != normalizedPrefix, entry.key.hasPrefix(normalizedPrefix),
                  seen.insert(entry.key).inserted else { continue }
            results.append(entry.word)
        }
        if results.count < 3, let dictionary {
            let matches = dictionary.matches(prefix: normalizedPrefix, excluding: seen)
            results.append(contentsOf: matches.prefix(3 - results.count).map(\.word))
        }
        return results.map { Self.matchCase(of: prefix, in: $0, language: language) }
    }

    private static let englishContractions = [
        "dont": "don't", "doesnt": "doesn't", "didnt": "didn't", "isnt": "isn't",
        "arent": "aren't", "wasnt": "wasn't", "werent": "weren't",
        "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't",
        "havent": "haven't", "hasnt": "hasn't", "hadnt": "hadn't"
    ]

    private static let persianCommonTypos = ["چزا": "چرا"]

    private func commonTypingCorrection(for word: String, language: KeyboardLanguage) -> String? {
        let key = Self.normalize(word)
        guard learned[language]?[key]?.confirmed != true else { return nil }
        switch language {
        case .persian:
            return Self.persianCommonTypos[key]
        case .english:
            guard !word.allSatisfy(\.isUppercase), let contraction = Self.englishContractions[key] else { return nil }
            return Self.matchCase(of: word, in: contraction, language: language)
        }
    }

    func canAutocorrect(_ word: String, language: KeyboardLanguage) -> Bool {
        if commonTypingCorrection(for: word, language: language) != nil { return true }
        let key = Self.normalize(word)
        let curated = language == .english ? Self.english : Self.persian
        let alphabet = language == .english ? Self.englishAlphabet : Self.persianAlphabet
        let minimumLength = language == .persian ? 2 : 3
        return (minimumLength...20).contains(key.count) && !word.contains("\u{200C}")
            && key.allSatisfy(alphabet.contains)
            && !(language == .english && word.allSatisfy(\.isUppercase))
            && (learned[language]?[key]?.count ?? 0) < 2
            && Self.dictionary(for: language).words[key] == nil
            && !curated.contains(where: { $0.key == key })
    }

    func correction(for word: String, language: KeyboardLanguage) -> String? {
        if let contraction = commonTypingCorrection(for: word, language: language) { return contraction }
        guard canAutocorrect(word, language: language) else { return nil }
        let key = Self.normalize(word)
        let dictionary = Self.dictionary(for: language)
        let alphabet = language == .english ? Self.englishAlphabet : Self.persianAlphabet
        let neighbors = language == .english ? Self.englishNeighbors : Self.persianNeighbors

        let shortWord = key.count == 2
        let minimumFrequency = shortWord ? 400 : 80
        var matches: [String: (entry: LexiconEntry, cost: Int)] = [:]
        func check(_ candidate: [Character], cost: Int) {
            let candidateKey = String(candidate)
            if let entry = dictionary.words[candidateKey], entry.frequency >= minimumFrequency {
                if cost < (matches[candidateKey]?.cost ?? Int.max) {
                    matches[candidateKey] = (entry, cost)
                }
            }
        }

        let letters = Array(key)
        for index in letters.indices {
            var edited = letters
            if !shortWord {
                edited.remove(at: index)
                check(edited, cost: 3)
                edited = letters
                if index + 1 < letters.count {
                    edited.swapAt(index, index + 1)
                    check(edited, cost: 2)
                }
            }
            for letter in neighbors[letters[index], default: []] {
                edited = letters
                edited[index] = letter
                check(edited, cost: 2)
            }
        }
        for index in 0...letters.count where !shortWord {
            for letter in alphabet {
                var edited = letters
                edited.insert(letter, at: index)
                check(edited, cost: 3)
            }
        }
        if matches.isEmpty, (5...8).contains(letters.count) {
            for first in letters.indices.dropLast() {
                var edited = letters
                for firstLetter in neighbors[letters[first], default: []] {
                    edited[first] = firstLetter
                    for second in (first + 1)..<letters.count {
                        for secondLetter in neighbors[letters[second], default: []] {
                            edited[second] = secondLetter
                            check(edited, cost: 4)
                        }
                        edited[second] = letters[second]
                    }
                }
            }
        }
        // Broader guesses require a common word, one matching edge, and only nearby substitutions.
        if matches.isEmpty, (5...12).contains(letters.count) {
            for entry in dictionary.commonWordsByLength[letters.count, default: []] {
                guard entry.key.first == letters.first || entry.key.last == letters.last else { continue }
                var edits = 0
                for (typed, intended) in zip(letters, entry.key) where typed != intended {
                    guard neighbors[typed]?.contains(intended) == true, edits < 4 else {
                        edits = 5
                        break
                    }
                    edits += 1
                }
                if edits <= 4 {
                    matches[entry.key] = (entry, edits * 2)
                }
            }
        }
        let personal = learned[language, default: [:]]
        for (candidateKey, word) in personal where word.count >= 2 && abs(candidateKey.count - letters.count) <= 1 {
            let cost = Self.typoDistance(letters, Array(candidateKey), neighbors: neighbors)
            guard !shortWord, cost <= 3 else { continue }
            let entry = dictionary.words[candidateKey] ?? LexiconEntry(key: candidateKey, word: word.text, frequency: 0)
            matches[candidateKey] = (entry, min(cost, matches[candidateKey]?.cost ?? cost))
        }

        func usage(_ entry: LexiconEntry) -> Int {
            let count = personal[entry.key]?.count ?? 0
            return count >= 2 ? count : 0
        }
        let ranked = matches.values.sorted {
            if $0.cost != $1.cost { return $0.cost < $1.cost }
            let left = usage($0.entry)
            let right = usage($1.entry)
            return left == right ? LexiconEntry.preferred($0.entry, $1.entry) : left > right
        }
        guard let best = ranked.first,
              best.cost < 4 || best.entry.frequency >= 400,
              ranked.count == 1 || best.cost < ranked[1].cost
                  || usage(best.entry) > usage(ranked[1].entry)
                  || (usage(best.entry) == 0 && best.entry.frequency >= ranked[1].entry.frequency * 3) else { return nil }
        return Self.matchCase(of: word, in: best.entry.word, language: language)
    }

    func canSearchForTypos(in word: String, language: KeyboardLanguage) -> Bool {
        let key = Self.normalize(word)
        let alphabet = language == .english ? Self.englishAlphabet : Self.persianAlphabet
        return (4...18).contains(key.count) && key.allSatisfy(alphabet.contains)
            && (learned[language]?[key]?.count ?? 0) < 2
            && Self.dictionary(for: language).words[key] == nil
    }

    struct TypoMatches {
        let words: [String]
        let automatic: String?
    }

    static func searchForTypos(in word: String, language: KeyboardLanguage,
                               cancelled: () -> Bool) -> TypoMatches {
        let key = Self.normalize(word)
        let letters = Array(key)
        let neighbors = language == .english ? Self.englishNeighbors : Self.persianNeighbors
        var best: [(entry: LexiconEntry, distance: Int)] = []
        let dictionary = Self.dictionary(for: language)
        for length in (letters.count - 2)...(letters.count + 2) {
            for candidate in dictionary.fuzzyWords[length, default: []] {
                if cancelled() { return TypoMatches(words: [], automatic: nil) }
                let sharesEdge = candidate.key.first == letters.first || candidate.key.last == letters.last
                let distance = typoDistance(letters, Array(candidate.key), neighbors: neighbors)
                guard distance <= (sharesEdge ? 6 : 4) else { continue }
                let index = best.firstIndex {
                    distance < $0.distance || (distance == $0.distance && LexiconEntry.preferred(candidate, $0.entry))
                } ?? best.count
                if index < 3 {
                    best.insert((candidate, distance), at: index)
                    if best.count > 3 { best.removeLast() }
                }
            }
        }
        let words = best.map { matchCase(of: word, in: $0.entry.word, language: language) }
        let certain = letters.count >= 5 && (best.first?.distance ?? Int.max) <= 4
            && (best.first?.entry.frequency ?? 0) >= 400
            && (best.count == 1 || best[0].distance < best[1].distance
                || best[0].entry.frequency >= best[1].entry.frequency * 4)
        return TypoMatches(words: words, automatic: certain ? words.first : nil)
    }

    // Search a two-column band and favor substitutions between nearby keys.
    private static func typoDistance(_ lhs: [Character], _ rhs: [Character],
                                     neighbors: [Character: [Character]]) -> Int {
        let outside = 7
        var beforePrevious = [Int](repeating: outside, count: rhs.count + 1)
        var previous = (0...rhs.count).map { $0 * 3 }
        var current = beforePrevious
        for row in 1...lhs.count {
            let start = max(1, row - 2)
            let end = min(rhs.count, row + 2)
            guard start <= end else { return outside }
            current[start - 1] = start == 1 ? row * 3 : outside
            if end < rhs.count { current[end + 1] = outside }
            for column in start...end {
                let typed = lhs[row - 1]
                let intended = rhs[column - 1]
                let replacement = typed == intended ? 0 : (neighbors[typed]?.contains(intended) == true ? 2 : 4)
                var distance = min(previous[column] + 3, current[column - 1] + 3,
                                   previous[column - 1] + replacement)
                if row > 1, column > 1, lhs[row - 1] == rhs[column - 2], lhs[row - 2] == rhs[column - 1] {
                    distance = min(distance, beforePrevious[column - 2] + 3)
                }
                current[column] = distance
            }
            swap(&beforePrevious, &previous)
            swap(&previous, &current)
        }
        return previous[rhs.count]
    }

    private static func matchCase(of prefix: String, in word: String, language: KeyboardLanguage) -> String {
        guard language == .english, prefix.first?.isUppercase == true else { return word }
        if prefix.count > 1, prefix.allSatisfy(\.isUppercase) { return word.uppercased() }
        return word.prefix(1).uppercased() + word.dropFirst()
    }

    private struct LexiconEntry {
        let key: String
        let word: String
        let frequency: Int

        static func preferred(_ lhs: Self, _ rhs: Self) -> Bool {
            if lhs.frequency != rhs.frequency { return lhs.frequency > rhs.frequency }
            return lhs.key < rhs.key
        }
    }

    private struct Lexicon {
        let words: [String: LexiconEntry]
        let sortedKeys: [String]
        let fuzzyWords: [Int: [LexiconEntry]]
        let commonWordsByLength: [Int: [LexiconEntry]]

        init(file: String) {
            var words: [String: LexiconEntry] = [:]
            if let url = Bundle.main.url(forResource: file, withExtension: "tsv", subdirectory: "Lexicons"),
               let content = try? String(contentsOf: url, encoding: .utf8) {
                for line in content.split(separator: "\n") {
                    let fields = line.split(separator: "\t", maxSplits: 1)
                    guard fields.count == 2, let frequency = Int(fields[1]) else { continue }
                    let spelling = WordCompletion.persianSpelling(String(fields[0]))
                    let key = WordCompletion.normalize(spelling)
                    guard frequency > (words[key]?.frequency ?? 0) else { continue }
                    words[key] = LexiconEntry(key: key, word: spelling, frequency: frequency)
                }
            }
            self.words = words
            sortedKeys = words.keys.sorted()
            fuzzyWords = Dictionary(grouping: words.values.filter { $0.frequency >= 20 }) { $0.key.count }
            commonWordsByLength = Dictionary(grouping: words.values.filter { $0.frequency >= 1_000 }) { $0.key.count }
        }

        private func firstIndex(for prefix: String) -> Int {
            var low = 0
            var high = sortedKeys.count
            while low < high {
                let middle = (low + high) / 2
                if sortedKeys[middle] < prefix { low = middle + 1 } else { high = middle }
            }
            return low
        }

        func hasCompletion(prefix: String) -> Bool {
            var index = firstIndex(for: prefix)
            if index < sortedKeys.count, sortedKeys[index] == prefix { index += 1 }
            return index < sortedKeys.count && sortedKeys[index].hasPrefix(prefix)
        }

        func matches(prefix: String, excluding: Set<String>) -> [LexiconEntry] {
            var best: [LexiconEntry] = []
            for key in sortedKeys[firstIndex(for: prefix)...] {
                guard key.hasPrefix(prefix) else { break }
                guard key != prefix, !excluding.contains(key), let entry = words[key] else { continue }
                let index = best.firstIndex { LexiconEntry.preferred(entry, $0) } ?? best.count
                if index < 3 {
                    best.insert(entry, at: index)
                    if best.count > 3 { best.removeLast() }
                }
            }
            return best
        }
    }

    private static let englishAlphabet = Array("abcdefghijklmnopqrstuvwxyz")
    private static let persianAlphabet = Array("اآأإؤئبپتثجچحخدذرزژسشصضطظعغفقکگلمنوهیةۀء")
    private static let englishNeighbors = keyNeighbors(KeyboardLayout.english)
    private static let persianNeighbors = keyNeighbors(KeyboardLayout.persian)
    private static let englishDictionary = Lexicon(file: "en")
    private static let persianDictionary = Lexicon(file: "fa")

    static func prepareDictionary(for language: KeyboardLanguage) {
        _ = dictionary(for: language)
    }

    private static func dictionary(for language: KeyboardLanguage) -> Lexicon {
        language == .english ? englishDictionary : persianDictionary
    }

    private static func keyNeighbors(_ layout: [String]) -> [Character: [Character]] {
        let rows = layout.map { Array($0) }
        var result: [Character: [Character]] = [:]
        for (row, keys) in rows.enumerated() {
            for (column, key) in keys.enumerated() {
                for nearbyRow in max(row - 1, 0)...min(row + 1, rows.count - 1) {
                    let nearby = rows[nearbyRow]
                    for nearbyColumn in nearby.indices where abs(nearbyColumn - column) <= 1 {
                        let neighbor = nearby[nearbyColumn]
                        if neighbor != key { result[key, default: []].append(neighbor) }
                    }
                }
            }
        }
        return result
    }

    private static func entries(_ words: String) -> [(key: String, word: String)] {
        words.split(whereSeparator: { $0.isWhitespace }).map {
            let word = String($0)
            return (normalize(word), word)
        }
    }

    private static let english = entries("""
        the that this there they their these them then those than thank thanks think thought through three
        and are all about after again also always another any around away able actually already almost although
        you your yours yourself yes yet yesterday young you're you've we'll we're it's don't can't won't isn't
        with will would what when where why who which while whether without work world write wrong word words
        for from first find feel few five four food free friend friends family future full really right ready
        hello help here how have has had his her him home hope house happy happen hard health hear heard heart
        good great going goes give get getting got glad game games group grow guess green
        can could come coming call called case change check choose clear close code color common complete
        like little life long look love live let learn leave left light late last list line
        time today tomorrow together tonight too take talk tell text thing things think try true turn type
        some something someone start stop still stay sorry sure same seeing see say said send sent soon small
        should show story school second since side set system simple space special support
        not now need never new next night nice name near number note notes nothing
        make making made maybe might more most move much must meet message morning month money moment
        know keep key keyboard okay one only other open over off often office once online order
        place play please people point part person picture phone photo plan print problem program project
        better best been being before because between both big back book bring buy build built busy
        down done day days does doing did different difficult door during drive doctor document
        every evening even ever end enough each easy early email enjoy example everything English
        understand use used using under until up update usual usually user very video view visit value
        want water way wait watch week weekend well went welcome whole window wish woman wonderful working
        read reading reply remember return room run running red reason report record real release result
        two ten hundred thousand minute minutes hour year years quick question quiet quite read ready
        answer afternoon appointment arrive available information important inside internet interesting
        typing tested testing test suggestion suggestions language Persian local learn learning letters
        thankyou hello howdy welcome weather weekend family message coffee breakfast lunch dinner
        apple application August April anywhere anybody anything anyone account access settings keyboard
        """)

    private static let persian = entries("""
        سلام سلامتی سلامت صبح شب شبانه ظهر عصر امروز امشب امسال امیدوارم امید امیدوار
        خوبی خوب خوبم خوبه خوب‌تر خوش خوشحال خوشحالم خوشبختانه خوش‌آمدی خبری خبر خبرها
        ممنون ممنونم مرسی متشکرم تشکر سپاس خواهش لطف لطفاً ببخشید بفرمایید به‌خیر خداحافظ
        دانشگاه دانشجو دانش‌آموز دانش دانشکده دانشجویان دانش‌آموزان دانستن دانا دانایی دانشمند
        دکتر دکمه دکور دکوراسیون دکان دفتر دوستان دوست دوستم دوستی دوباره دیروز دیر دیشب دنیا
        خانه خونه خواب خوابیدن خوردن خورد خوردم خرید خیابان خیلی خواستم خواستن خواهیم خانواده
        تهران تهرانم ایران ایرانی زبان فارسی انگلیسی انگلیسم آموزش آموزگار آشنایی آشنا آغاز آخر آینده
        هست هستم هستی هستند نیست نیستم نیستی بودن بود بودم بودی بودند باش باشه باشد باشم باشید
        می‌روم می‌رم می‌روی می‌رود می‌رویم می‌خوام می‌خواهم می‌خواهی می‌خواهد می‌شود می‌شه می‌کنم می‌کنی می‌کند
        می‌گم می‌گویم می‌گفت می‌دونم می‌دانم می‌دانی می‌تونم می‌توانم می‌رسد می‌نویسم می‌بینم می‌آیم میام
        برای براش برام برو برم برگرد برگردم برات بعد بعداً بعدی ببین ببینم بگو بگم بریم بیام بیا بیار
        بیاور بیاورم بیشتر بیشترین بسیار بدون بودن بده بدی بدهم بدهید باید باشه باشیم بهتر بهترین
        کار کاری کارم کارها کاربر کاربری کارکرد کلاس کتاب کتابخانه کلمه کلمات کلید کیبورد کنار کجا چرا
        چه چقدر چطور چگونه چند چنده چیز چیزی نتیجه جمله جملات جدید جایی جای جلسه جمعه جنوب
        برنامه برنامه‌ریزی پروژه پیام پیام‌ها پیشنهاد پیشنهادی پشتیبانی پاسخ پرسش پرسیدن پیدا پیش پیشرفت
        شماره شدم شده شد شما شمایید شاید شروع شکل شهر شیر شکر شماها شنیدم شلوغ شاد
        غذا قهوه قدم قبل قبول قبولم قرار قرارم قلب قیمت قشنگ قیمتش قانون قاعده قاعدتاً
        موسیقی ماشین ماه ماهی محیط موضوع مهم مهربان مهمان مدرسه مدیر مردم مردمی مشکل مشکلات
        متوجه متفاوت متن متنی مطالعه مطلب مقاله مکان مکالمه معنی معنا معمولاً معمولی ممکن ممکنه
        روز روزها روزانه روزنامه راه راحت راحتی رفت رفتن رفتم رسیدم رسید ردیف راست رسیدگی
        سال هفته هفت هنوز همیشه همین همان همه همچنین همون همراه همراهی همان‌طور همراهان
        سفر سفری سهم ساعت ساعت‌ها سخت سختی ساده ساده‌تر سلام سرویس سرعت سریع سریع‌تر
        فردا فردایی فرصت فاصله فصل فروش فروشگاه فرودگاه فارسی‌زبان فعال فعالیت فکر فکرم فکری
        نوشت نوشتن نوشتم نوشتی نوشیدن نوشته نوشتاری نگاه نگاهی نکته نکات نیاز نیازم نبود نبودم
        انتخاب انتخابی انجام انجامش انجمن اندروید اندازه اندازه‌گیری انتظار اینترنت آیفون اپل اپلیکیشن
        اطلاعات اطلاع اعتبار استفاده استفاده‌کننده ارسال اضافه اعداد عدد اسم اسامی الان البته اصلاً
        اگر ایشون این اینجا این‌طور اونا اون اونجا آن آنها آن‌ها ایشان یکی یک یکم یک‌بار یادت یاد یادگیری
        گوشی گوشی‌ام گرفتن گرفتم گرفتی گفت گفتن گفتم گفتی گفته گوش گروه گروهی گردش گل گذاشتم
        پایان پایانش پاییز تابستان زمستان بهار باران برف وقت وقتی وقتش ورودی ورود خروج
        نسخه نسخه‌ها تنظیم تنظیمات تغییر تغییرات تکمیل کامل کمک کم کم‌تر تمام تمامش تمرین تمرین‌ها
        تبدیل تایپ تایپ‌کردن تست تجربه ترجمه ترکیب ترتیب تعداد تعریف تعمیر تأیید تأثیر
        """)
}
