import UIKit

@MainActor
final class TopNavigationLayout {
    private var contentConstraints: [NSLayoutConstraint] = []

    /// Installs a row that follows safe-area changes after presentation and rotation.
    func install(_ buttons: [UIButton], in parent: UIView, topOffset: CGFloat = 8) {
        guard let first = buttons.first, let last = buttons.last else { return }
        let safe = parent.safeAreaLayoutGuide
        let inset = CinemaStyle.inset
        buttons.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        var constraints = [
            first.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: inset),
            first.topAnchor.constraint(equalTo: safe.topAnchor, constant: topOffset),
        ]

        for (index, button) in buttons.enumerated() {
            constraints.append(button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44))
            if index > 0 {
                constraints += [
                    button.leadingAnchor.constraint(equalTo: buttons[index - 1].trailingAnchor, constant: 10),
                    button.topAnchor.constraint(equalTo: first.topAnchor),
                    button.widthAnchor.constraint(equalTo: first.widthAnchor),
                    button.heightAnchor.constraint(equalTo: first.heightAnchor),
                ]
            }
        }

        if buttons.count == 1 {
            constraints.append(first.widthAnchor.constraint(equalToConstant: 120))
            constraints.append(
                first.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -inset)
            )
        } else {
            constraints.append(
                last.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -inset)
            )
        }

        NSLayoutConstraint.activate(constraints)
    }

    func installContent(
        _ content: UIView, below row: UIView, in parent: UIView, spacing: CGFloat = 10
    ) {
        NSLayoutConstraint.deactivate(contentConstraints)
        content.translatesAutoresizingMaskIntoConstraints = false
        contentConstraints = [
            content.topAnchor.constraint(equalTo: row.bottomAnchor, constant: spacing),
            content.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ]

        NSLayoutConstraint.activate(contentConstraints)
    }

    func installMovies(
        searchFrame: UIView, searchBar: UISearchBar, categories: UIView, table: UIView,
        below back: UIView, in parent: UIView
    ) {
        NSLayoutConstraint.deactivate(contentConstraints)
        for item in [searchFrame, searchBar, categories, table] {
            item.translatesAutoresizingMaskIntoConstraints = false
        }

        let safe = parent.safeAreaLayoutGuide
        contentConstraints = [
            searchFrame.topAnchor.constraint(equalTo: back.bottomAnchor, constant: 6),
            searchFrame.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            searchFrame.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            searchFrame.heightAnchor.constraint(equalToConstant: 40),
            searchBar.topAnchor.constraint(equalTo: searchFrame.topAnchor),
            searchBar.bottomAnchor.constraint(equalTo: searchFrame.bottomAnchor),
            searchBar.leadingAnchor.constraint(equalTo: searchFrame.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: searchFrame.trailingAnchor),
            categories.topAnchor.constraint(equalTo: searchFrame.bottomAnchor, constant: 6),
            categories.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            categories.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            categories.heightAnchor.constraint(equalToConstant: 40),
            table.topAnchor.constraint(equalTo: categories.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ]

        NSLayoutConstraint.activate(contentConstraints)
    }

    func update(_ buttons: [UIButton], in parent: UIView, topOffset: CGFloat) {
        guard !buttons.isEmpty else { return }

        let inset = CinemaStyle.inset
        let gap: CGFloat = 10
        let available = max(0, parent.bounds.width - 2 * inset)
        let width = max(0, (available - CGFloat(buttons.count - 1) * gap) / CGFloat(buttons.count))
        var x = inset

        for button in buttons {
            let fitted = button.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            let buttonWidth = buttons.count == 1 ? min(available, max(120, fitted.width + 16)) : width
            button.frame = CGRect(
                x: x, y: parent.safeAreaInsets.top + topOffset,
                width: buttonWidth, height: max(44, fitted.height)
            )
            x += buttonWidth + gap
        }
    }
}
