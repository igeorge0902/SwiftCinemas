import UIKit

@MainActor
final class MovieCardLayout {
    static let browseHeight: CGFloat = 160
    private var shared: [NSLayoutConstraint] = []
    private var full: [NSLayoutConstraint] = []
    private var compact: [NSLayoutConstraint] = []
    func install(in parent: UIView, image: UIImageView, title: UILabel,
                 rating: UILabel, favorite: UIButton) {
        precondition(full.isEmpty && compact.isEmpty)
        [image, title, rating, favorite].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        shared = []
        full = [
            image.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: 10),
            image.topAnchor.constraint(equalTo: parent.topAnchor, constant: 10),
            image.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -10),
            image.widthAnchor.constraint(equalToConstant: 80),
            image.heightAnchor.constraint(greaterThanOrEqualToConstant: 76),
            title.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 12),
            title.topAnchor.constraint(equalTo: parent.topAnchor, constant: 12),
            title.trailingAnchor.constraint(lessThanOrEqualTo: favorite.leadingAnchor, constant: -8),
            rating.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            rating.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            rating.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            rating.bottomAnchor.constraint(lessThanOrEqualTo: parent.bottomAnchor, constant: -10),
            favorite.topAnchor.constraint(equalTo: parent.topAnchor, constant: 8),
            favorite.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -12),
            favorite.widthAnchor.constraint(equalToConstant: 32),
            favorite.heightAnchor.constraint(equalToConstant: 32)
        ]
        compact = [
            title.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: 12),
            title.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -12),
            title.centerYAnchor.constraint(equalTo: parent.centerYAnchor)
        ]
        NSLayoutConstraint.activate(shared + full)
    }
    func setCompact(_ value: Bool) {
        // A cell can switch modes after reuse: deactivate one complete set before enabling the other.
        NSLayoutConstraint.deactivate(value ? full : compact)
        NSLayoutConstraint.activate(value ? compact : full)
    }
    func uninstall() {
        NSLayoutConstraint.deactivate(shared + full + compact)
        shared.removeAll(); full.removeAll(); compact.removeAll()
    }
}
