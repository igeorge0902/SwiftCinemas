import UIKit

@MainActor
final class HomeLayout {
    private enum Metrics {
        static let introTop: CGFloat = 16
        static let introSide: CGFloat = 20
        static let sheetTop: CGFloat = 12
        static let sheetBottom: CGFloat = 12
        static let sheetInitialHeight: CGFloat = 300
        static let menuHeight: CGFloat = 56
        static let menuControlMinimum: CGFloat = 44
    }

    private var constraints: [NSLayoutConstraint] = []
    private var sheetHeight: NSLayoutConstraint?
    private var menuInstalled = false
    private weak var image: UIImageView?
    private weak var shade: UIView?

    func installBackdrop(
        in parent: UIView, image: UIImageView, shade: UIView, intro: UIStackView, masthead: UIStackView
    ) {
        precondition(constraints.isEmpty)
        self.image = image
        self.shade = shade
        intro.axis = .vertical
        intro.spacing = 48
        masthead.axis = .horizontal
        image.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        image.frame = parent.bounds
        shade.frame = parent.bounds
        intro.translatesAutoresizingMaskIntoConstraints = false
        let safe = parent.safeAreaLayoutGuide
        constraints = [
            intro.topAnchor.constraint(equalTo: safe.topAnchor, constant: Metrics.introTop),
            intro.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: Metrics.introSide),
            intro.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -Metrics.introSide),
        ]
        NSLayoutConstraint.activate(constraints)
    }

    func installBottomMenu(
        _ toolbar: UIToolbar, background: UIView, items: [UIBarButtonItem], in parent: UIView
    ) {
        precondition(!menuInstalled)
        menuInstalled = true
        background.translatesAutoresizingMaskIntoConstraints = false
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        let safe = parent.safeAreaLayoutGuide
        var added = [
            background.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            background.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            background.topAnchor.constraint(equalTo: toolbar.topAnchor),
            background.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
            toolbar.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            toolbar.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: Metrics.menuHeight),
        ]
        for item in items {
            // Let the original custom button size itself; one storyboard item has width 10.
            item.width = 0
            if let button = item.customView as? UIButton {
                button.translatesAutoresizingMaskIntoConstraints = false
                added.append(
                    button.widthAnchor.constraint(greaterThanOrEqualToConstant: Metrics.menuControlMinimum)
                )
                added.append(button.heightAnchor.constraint(equalToConstant: Metrics.menuControlMinimum))
            }
        }
        constraints += added
        NSLayoutConstraint.activate(added)
    }

    func installSheet(_ sheet: UIView, above menu: UIView, in parent: UIView) {
        precondition(sheetHeight == nil)
        sheet.translatesAutoresizingMaskIntoConstraints = false
        let safe = parent.safeAreaLayoutGuide
        let height = sheet.heightAnchor.constraint(equalToConstant: Metrics.sheetInitialHeight)
        let added = [
            sheet.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: CinemaStyle.inset),
            sheet.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -CinemaStyle.inset),
            sheet.bottomAnchor.constraint(equalTo: menu.topAnchor, constant: -Metrics.sheetBottom),
            height,
        ]
        constraints += added
        sheetHeight = height
        NSLayoutConstraint.activate(added)
    }

    func setSheetHeight(_ value: CGFloat) {
        sheetHeight?.constant = value
    }

    func availableHeight(in parent: UIView, above menu: UIView) -> CGFloat? {
        // Wait for real geometry; a zero frame during initial layout is not a height.
        guard
            parent.window != nil, parent.bounds.width > 0, parent.bounds.height > 0,
            menu.superview === parent, menu.bounds.width > 0, menu.bounds.height > 0
        else { return nil }

        let menuTop = menu.convert(menu.bounds, to: parent).minY
        let available =
            menuTop - Metrics.sheetBottom - parent.safeAreaLayoutGuide.layoutFrame.minY - Metrics.sheetTop
        return available > 0 ? available : nil
    }

    func updateBackdrop(in parent: UIView) {
        image?.frame = parent.bounds
        shade?.frame = parent.bounds
    }

    func uninstall() {
        NSLayoutConstraint.deactivate(constraints)
        constraints.removeAll()
        sheetHeight = nil
        menuInstalled = false
        image = nil
        shade = nil
    }
}
