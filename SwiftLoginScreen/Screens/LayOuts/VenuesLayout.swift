import UIKit

@MainActor
final class VenuesLayout {
    enum Metrics {
        static let outer: CGFloat = 12
        static let cardHeight: CGFloat = 170
        static let inner: CGFloat = 16
        static let labelTop: CGFloat = 14
        static let labelHeight: CGFloat = 78
        static let gap: CGFloat = 10
        static let buttonHeight: CGFloat = 46
        static let topNavigationOffset: CGFloat = 12
        static let compactRowHeight: CGFloat = 60
        static let expandedAdminRowHeight: CGFloat = 94
        static let standardVenueRowHeight: CGFloat = 94
        static let tableInsets = UIEdgeInsets(top: 6, left: 0, bottom: 2, right: 0)
        static let buttonInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        static let venueSymbolSize: CGFloat = 32
        static let venueImageSize = CGSize(width: 64, height: 64)
        static let imageTextPadding: CGFloat = 12
        static let capacityContainerSize = CGSize(width: 108, height: 24)
        static let capacityHeight: CGFloat = 20
        static let capacityMinimumWidth: CGFloat = 84
    }

    func makeCapacityAccessory(with label: UILabel) -> UIView {
        let container = UIView(frame: CGRect(origin: .zero, size: Metrics.capacityContainerSize))
        container.backgroundColor = .clear
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.heightAnchor.constraint(equalToConstant: Metrics.capacityHeight),
            label.widthAnchor.constraint(greaterThanOrEqualToConstant: Metrics.capacityMinimumWidth),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    func update(in parent: UIView, backButton: UIView, details: UIView, label: UILabel,
                continueButton: UIButton, table: UITableView, hidesDetails: Bool) {
        let safeBottom = max(parent.safeAreaInsets.bottom, Metrics.outer)
        details.isHidden = hidesDetails
        if !hidesDetails {
            details.frame = CGRect(x: Metrics.outer,
                y: parent.bounds.height - Metrics.cardHeight - safeBottom,
                width: max(0, parent.bounds.width - 2 * Metrics.outer),
                height: Metrics.cardHeight + safeBottom)
            label.frame = CGRect(x: Metrics.inner, y: Metrics.labelTop,
                width: max(0, details.bounds.width - 2 * Metrics.inner), height: Metrics.labelHeight)
            continueButton.frame = CGRect(x: Metrics.inner, y: label.frame.maxY + Metrics.gap,
                width: max(0, details.bounds.width - 2 * Metrics.inner), height: Metrics.buttonHeight)
        }
        let top = backButton.frame.maxY + Metrics.outer
        let bottom = hidesDetails ? safeBottom + 8 : parent.bounds.height - details.frame.minY + Metrics.gap
        table.frame = CGRect(x: Metrics.outer, y: top,
            width: max(0, parent.bounds.width - 2 * Metrics.outer),
            height: max(0, parent.bounds.height - top - bottom))
    }
}
