import UIKit

@MainActor
final class TrendingSheetLayout {
    private enum Metrics {
        static let top: CGFloat = 8
        static let bottom: CGFloat = 12
        static let minimumControl: CGFloat = 44
    }

    private var constraints: [NSLayoutConstraint] = []
    private var maxHeight: CGFloat = 600
    private var collapsedHeight: CGFloat {
        min(maxHeight, max(260, UIFont.preferredFont(forTextStyle: .body).lineHeight * 3 + 200))
    }

    func install(in parent: UIView, stack: UIStackView, handle: UIButton, status: UIButton) {
        precondition(constraints.isEmpty)
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        let statusHeight = status.heightAnchor.constraint(
            greaterThanOrEqualToConstant: Metrics.minimumControl
        )
        statusHeight.priority = .defaultHigh
        constraints = [
            stack.topAnchor.constraint(equalTo: parent.topAnchor, constant: Metrics.top),
            stack.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -Metrics.bottom),
            handle.heightAnchor.constraint(greaterThanOrEqualToConstant: Metrics.minimumControl),
            statusHeight,
        ]
        NSLayoutConstraint.activate(constraints)
    }

    func uninstall() {
        NSLayoutConstraint.deactivate(constraints)
        constraints.removeAll()
    }

    func isNewHeight(_ value: CGFloat) -> Bool {
        abs(max(1, value) - maxHeight) > 0.5
    }

    func setAvailableHeight(_ value: CGFloat) {
        maxHeight = max(1, value)
    }

    func height(for progress: CGFloat) -> CGFloat {
        TrendingInterpolation.blend(collapsedHeight, maxHeight, progress)
    }
}
