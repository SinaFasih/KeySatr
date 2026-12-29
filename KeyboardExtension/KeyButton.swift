import UIKit

enum KeyboardPalette {
    private static let lightControl = UIColor(white: 179.0 / 255, alpha: 1)

    static let background = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 34.0 / 255, alpha: 1) : UIColor(red: 0.89, green: 0.93, blue: 0.94, alpha: 1)
    }
    static let key = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 110.0 / 255, alpha: 1) : .white
    }
    static let control = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 61.0 / 255, alpha: 1) : lightControl
    }
    static let ink = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 0.96, alpha: 1) : UIColor(red: 0.10, green: 0.19, blue: 0.23, alpha: 1)
    }
    static let accent = UIColor(white: 0.48, alpha: 1)

    static func readableInk(on background: UIColor) -> UIColor {
        UIColor { traits in
            func luminance(_ color: UIColor) -> CGFloat {
                var red: CGFloat = 0
                var green: CGFloat = 0
                var blue: CGFloat = 0
                guard color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: nil) else { return 0 }
                func linear(_ channel: CGFloat) -> CGFloat {
                    channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
                }
                return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
            }
            let surface = luminance(background)
            let foreground = luminance(ink)
            let ratio = (max(surface, foreground) + 0.05) / (min(surface, foreground) + 0.05)
            if ratio >= 4.5 { return ink.resolvedColor(with: traits) }
            return surface > 0.179 ? .black : .white
        }
    }
}

final class KeyButton: UIButton {
    var restingColor: UIColor = KeyboardPalette.key {
        didSet {
            guard oldValue != restingColor else { return }
            updateAppearance()
        }
    }
    var keyValue: String = ""
    var isLetter = false
    var letterRow = 0
    var letterColumn = 0
    var highlightChanged: ((KeyButton) -> Void)?

    init(title: String, fontSize: CGFloat, color: UIColor = KeyboardPalette.key) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        restingColor = color
        layer.cornerRadius = 8
        clipsToBounds = true
        setTitle(title, for: .normal)
        setTitleColor(KeyboardPalette.ink, for: .normal)
        titleLabel?.font = .systemFont(ofSize: fontSize, weight: .medium)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.55
        titleLabel?.lineBreakMode = .byClipping
        titleLabel?.textAlignment = .center
        tintColor = KeyboardPalette.ink
        accessibilityLabel = title
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError("Programmatic keyboard only") }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted else { return }
            updateBackground()
            highlightChanged?(self)
        }
    }

    private func updateBackground() {
        backgroundColor = isHighlighted ? restingColor.withAlphaComponent(0.58) : restingColor
    }

    private func updateAppearance() {
        let foreground = KeyboardPalette.readableInk(on: restingColor)
        setTitleColor(foreground, for: .normal)
        tintColor = foreground
        updateBackground()
    }
}
