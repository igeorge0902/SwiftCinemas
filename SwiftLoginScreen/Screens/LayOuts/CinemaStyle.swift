import UIKit

@MainActor
enum CinemaStyle {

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
        view.backgroundColor = surface
        view.layer.cornerRadius = cardRadius
        view.layer.cornerCurve = .continuous
        view.clipsToBounds = true
    }

    static func applyPrimaryButton(to button: UIButton) {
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
    
    enum PopoverUIStyle {
        static let selectedRowBackground = UIColor.tertiarySystemFill
        static let defaultRowBackground = UIColor.systemBackground
        static let searchBorder = UIColor.separator
        static let chipTitle = UIColor.label
        static let chipActiveBackground = UIColor.secondarySystemFill
        static let chipBackground = UIColor.tertiarySystemFill
        static let chipBorder = UIColor.separator
    }

    @MainActor
    enum VenueUIStyle {
        static let selectedRowBackground = UIColor.tertiarySystemFill
        static let defaultRowBackground = UIColor.white
        static let accessoryChipBackground = UIColor.tertiarySystemFill
        static let accessoryChipBorder = UIColor.separator
        static let accessoryText = UIColor.secondaryLabel
        static let detailText = UIColor.secondaryLabel
        static let disabledButtonBackground = UIColor.systemGray
        static let adminRowFont = UIFont.systemFont(ofSize: 14)
        static let selectedAdminRowFont = UIFont.systemFont(ofSize: 14, weight: .semibold)
        static let adminDetailFont = UIFont.systemFont(ofSize: 12)
        static let capacityFont = UIFont.systemFont(ofSize: 10, weight: .regular)
        static let imageCornerRadius: CGFloat = 8
        static let tableCornerRadius: CGFloat = 14
        static let capacityCornerRadius: CGFloat = 10
        static let capacityBorderWidth: CGFloat = 1

        static func applyBookingSelection(to cell: UITableViewCell, isSelected: Bool) {
            var background = UIBackgroundConfiguration.listGroupedCell()
            background.backgroundColor = isSelected ? CinemaStyle.selectedSurface : CinemaStyle.white
            background.cornerRadius = CinemaStyle.radiusMedium
            background.strokeColor = isSelected ? CinemaStyle.accent : CinemaStyle.separator
            background.strokeWidth = isSelected ? 1.5 : 0.5
            cell.automaticallyUpdatesBackgroundConfiguration = false
            cell.backgroundConfiguration = background
            cell.contentView.backgroundColor = .clear
            cell.accessoryType = isSelected ? .checkmark : .disclosureIndicator
            if isSelected {
                cell.accessibilityTraits.insert(.selected)
            } else {
                cell.accessibilityTraits.remove(.selected)
            }
        }
    }
}
