import UIKit

@MainActor
enum CinemaStyle {
    // Exported design values: design-tokens.json is the source of truth.
    // The font token is Inter; these examples use preferred text styles for Dynamic Type.
    static let ink = UIColor(red: 16 / 255, green: 24 / 255, blue: 32 / 255, alpha: 1)
    static let secondary = UIColor(red: 89 / 255, green: 103 / 255, blue: 121 / 255, alpha: 1)
    static let muted = UIColor(red: 102 / 255, green: 117 / 255, blue: 138 / 255, alpha: 1)
    static let surface = UIColor(red: 243 / 255, green: 245 / 255, blue: 248 / 255, alpha: 1)
    static let white = UIColor.white
    static let line = UIColor(red: 221 / 255, green: 227 / 255, blue: 234 / 255, alpha: 1)
    static let blue = UIColor(red: 0 / 255, green: 122 / 255, blue: 255 / 255, alpha: 1)
    static let blueTint = UIColor(red: 231 / 255, green: 242 / 255, blue: 255 / 255, alpha: 1)
    static let disabled = UIColor(red: 229 / 255, green: 233 / 255, blue: 238 / 255, alpha: 1)
    static let map = UIColor(red: 232 / 255, green: 238 / 255, blue: 231 / 255, alpha: 1)
    static let red = UIColor(red: 229 / 255, green: 72 / 255, blue: 97 / 255, alpha: 1)

    // Semantic aliases keep controllers independent of repeated literals.
    static let canvas = surface
    static let text = ink
    static let secondaryText = secondary
    static let separator = line
    static let accent = blue
    static let destructive = red
    static let trendingSurface = UIColor(red: 16 / 255, green: 24 / 255, blue: 32 / 255, alpha: 1)
    static let trendingText = UIColor.white
    static let selectedSurface = blueTint
    static let unavailableSurface = disabled
    static let overlayScrim = UIColor.black.withAlphaComponent(0.55)
    // Exported spacing and radius scales: keep repeated design values here.
    static let space4: CGFloat = 4
    static let space8: CGFloat = 8
    static let space12: CGFloat = 12
    static let space16: CGFloat = 16
    static let space20: CGFloat = 20
    static let space24: CGFloat = 24
    static let space32: CGFloat = 32
    static let space48: CGFloat = 48
    static let inset = space16
    static let gap = space12
    static let cardRadius: CGFloat = 16
    static let radiusSmall: CGFloat = 12
    static let radiusMedium: CGFloat = 16
    static let radiusLarge: CGFloat = 20
    static let radiusExtraLarge: CGFloat = 28

    static func applyCard(to view: UIView) {
        // Shared appearance belongs here; this does not decide the view's size or position.
        view.backgroundColor = surface
        view.layer.cornerRadius = cardRadius
        view.layer.cornerCurve = .continuous
        view.clipsToBounds = true
    }

    static func applyPrimaryButton(to button: UIButton) {
        // Keep shared styling consistent while each screen keeps its own action and layout.
        button.backgroundColor = accent
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.layer.cornerRadius = 12
        button.layer.cornerCurve = .continuous
    }

    static func applyDarkButton(to button: UIButton) {
        applyPrimaryButton(to: button)
        button.backgroundColor = trendingSurface
        button.setTitleColor(trendingText, for: .normal)
        button.setTitleColor(secondaryText, for: .disabled)
    }
}
