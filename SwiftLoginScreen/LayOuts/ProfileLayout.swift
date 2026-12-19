import UIKit

@MainActor
final class ProfileLayout {
    private var constraints: [NSLayoutConstraint] = []

    func install(
        in parent: UIView, back: UIButton, title: UILabel, card: UIView,
        name: UILabel, email: UILabel, preferences: UILabel,
        purchases: UIButton, admin: UIButton, news: UIView,
        events: UIButton, logout: UIButton
    ) {
        precondition(constraints.isEmpty)
        let views: [UIView] = [
            title, card, name, email, preferences,
            purchases, admin, news, events, logout,
        ]
        views.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let safe = parent.safeAreaLayoutGuide
        constraints = [
            title.leadingAnchor.constraint(equalTo: back.trailingAnchor, constant: CinemaStyle.space12),
            title.centerYAnchor.constraint(equalTo: back.centerYAnchor),
            title.trailingAnchor.constraint(
                lessThanOrEqualTo: safe.trailingAnchor, constant: -CinemaStyle.space16
            ),
            card.topAnchor.constraint(equalTo: back.bottomAnchor, constant: CinemaStyle.space24),
            card.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: CinemaStyle.space20),
            card.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -CinemaStyle.space20),
            name.topAnchor.constraint(equalTo: card.topAnchor, constant: CinemaStyle.space20),
            name.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: CinemaStyle.space20),
            name.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -CinemaStyle.space20),
            email.topAnchor.constraint(equalTo: name.bottomAnchor, constant: CinemaStyle.space4),
            email.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            email.trailingAnchor.constraint(equalTo: name.trailingAnchor),
            preferences.topAnchor.constraint(equalTo: email.bottomAnchor, constant: CinemaStyle.space16),
            preferences.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            preferences.trailingAnchor.constraint(equalTo: name.trailingAnchor),
            preferences.bottomAnchor.constraint(
                equalTo: card.bottomAnchor, constant: -CinemaStyle.space16
            ),
            purchases.topAnchor.constraint(equalTo: card.bottomAnchor, constant: CinemaStyle.space20),
            admin.topAnchor.constraint(equalTo: purchases.bottomAnchor, constant: CinemaStyle.space12),
            news.topAnchor.constraint(equalTo: admin.bottomAnchor, constant: CinemaStyle.space12),
            events.topAnchor.constraint(equalTo: news.bottomAnchor, constant: CinemaStyle.space12),
            logout.topAnchor.constraint(equalTo: events.bottomAnchor, constant: CinemaStyle.space32),
            logout.leadingAnchor.constraint(equalTo: purchases.leadingAnchor),
            logout.trailingAnchor.constraint(equalTo: purchases.trailingAnchor),
            logout.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            logout.bottomAnchor.constraint(
                lessThanOrEqualTo: safe.bottomAnchor, constant: -CinemaStyle.space16
            ),
        ]
        for row in [purchases, admin, events] {
            constraints += [
                row.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                row.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                row.heightAnchor.constraint(greaterThanOrEqualToConstant: 62),
            ]
        }
        constraints += [
            news.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            news.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            news.heightAnchor.constraint(greaterThanOrEqualToConstant: 62),
        ]
        NSLayoutConstraint.activate(constraints)
    }

    func uninstall() {
        NSLayoutConstraint.deactivate(constraints)
        constraints.removeAll()
    }
}
