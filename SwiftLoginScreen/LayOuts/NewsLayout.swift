import UIKit

@MainActor
final class NewsListLayout {
    private var constraints: [NSLayoutConstraint] = []
    func install(_ stack: UIStackView, in parent: UIView) {
        precondition(constraints.isEmpty)
        // This helper owns one activation set; keep it paired with one stack installation.
        stack.translatesAutoresizingMaskIntoConstraints = false
        constraints = [
            // The stack's top respects the system bar; the table can extend to the bottom of its parent.
            stack.topAnchor.constraint(equalTo: parent.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ]
        NSLayoutConstraint.activate(constraints)
    }

    func uninstall() {
        NSLayoutConstraint.deactivate(constraints)
        constraints.removeAll()
    }
}
