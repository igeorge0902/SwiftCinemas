// MenuVC.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import SafariServices
import SwiftyJSON
import UIKit

class MenuVC: UIViewController, HasAppServices {
    // MARK: Internal

    var appServices: AppServices!
    private lazy var viewModel = MenuViewModel(
        auth: .shared,
        gateway: appServices.loginGateway,
        images: appServices.images,
        newsEvents: .shared
    )

    /// Unread News Events banner and its flows; the top inset keeps Back/Purchases tappable.
    private lazy var newsEventsCoordinator = NewsEventsFlowCoordinator(
        host: self, data: .shared, placement: .top, inset: 50
    )

    lazy var session: URLSession = .sharedCustomSession

    // MARK: - Lifecycle Methods

    override func viewDidLoad() {
        super.viewDidLoad()
        injectAppServicesIfNeeded()
        setupUI()
        bindViewModel()
        loadCookies()
        getUser()
        loadNewsScreen()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Refresh after returning from another screen, including a cancelled save.
        if !viewModel.hasNewsRequest {
            loadNewsScreen()
        }
        viewModel.refreshUnreadNewsEvents()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        viewModel.disappear()
    }

    override func prepare(for segue: UIStoryboardSegue, sender _: Any?) {
        if segue.identifier == "goto_mypurchases" {
            _ = segue.destination as? PurchasesVC
        }
    }

    // MARK: - Networking

    func getUser() {
        Task { [weak self] in
            guard let self else { return }

            await viewModel.loadProfile()
        }
    }

    // MARK: Private

    // MARK: - UI Elements

    private let profileLayout = ProfileLayout()
    private lazy var profileCard = createProfileCard()
    private lazy var usernameTitleLabel = createFieldTitleLabel(text: "Username")
    private lazy var usernameValueLabel = createFieldValueLabel()
    private lazy var emailTitleLabel = createFieldTitleLabel(text: "Email")
    private lazy var emailValueLabel = createFieldValueLabel()
    private lazy var imageView = createImageView()
    private lazy var adminButton = createButton(title: "Admin", action: #selector(admin))
    private let screenNewsSwitch = UISwitch()
    private let screenNewsStatusLabel = UILabel()
    private lazy var screenNewsRow = createScreenNewsRow()
    private lazy var newsEventsButton: UIButton = {
        let button = createButton(title: "News events", action: #selector(openNewsEvents))
        button.accessibilityIdentifier = "newsEvents.openList"
        return button
    }()

    private let profileTitleLabel = UILabel()
    private let accountPreferencesLabel = UILabel()
    private lazy var purchasesButton = createButton(
        title: "Purchases", action: #selector(navigateToPurchases)
    )
    private lazy var logoutButton = createButton(
        title: "Logout", action: #selector(logoutTapped(_:))
    )

    private let url = URL(string: URLManager.login("/logout"))
    private var sessionCookieValue = ""

    private var items = [JSON]()

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = CinemaStyle.canvas
        let backButton = addTopNavigationButtons(
            [
                (title: "Back", action: #selector(navigateBack)),
            ], topOffset: 12
        )[0]
        backButton.setTitle(nil, for: .normal)
        backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        backButton.tintColor = CinemaStyle.text
        backButton.backgroundColor = .clear
        backButton.layer.cornerRadius = 0
        TopNavigationLayout().install([backButton], in: view, topOffset: 12)

        profileTitleLabel.text = "Profile"
        profileTitleLabel.font = .preferredFont(forTextStyle: .title2)
        profileTitleLabel.adjustsFontForContentSizeCategory = true
        profileTitleLabel.textColor = CinemaStyle.text
        accountPreferencesLabel.text = "Account & preferences"
        accountPreferencesLabel.font = .preferredFont(forTextStyle: .subheadline)
        accountPreferencesLabel.adjustsFontForContentSizeCategory = true
        accountPreferencesLabel.textColor = CinemaStyle.muted

        CinemaStyle.applyCard(to: profileCard)
        profileCard.backgroundColor = CinemaStyle.white
        profileCard.layer.cornerRadius = CinemaStyle.radiusLarge
        for row in [purchasesButton, adminButton, newsEventsButton] {
            row.backgroundColor = CinemaStyle.white
            row.layer.cornerRadius = CinemaStyle.radiusMedium
            row.layer.borderWidth = 0.5
            row.layer.borderColor = CinemaStyle.separator.cgColor
            row.contentHorizontalAlignment = .left
            row.titleLabel?.font = .preferredFont(forTextStyle: .body)
            row.titleLabel?.adjustsFontForContentSizeCategory = true
            row.setTitleColor(CinemaStyle.text, for: .normal)
            row.setTitleColor(CinemaStyle.secondaryText, for: .disabled)
            row.tintColor = CinemaStyle.accent
        }
        purchasesButton.setImage(UIImage(systemName: "bag"), for: .normal)
        adminButton.setTitle("Admin", for: .normal)
        adminButton.setImage(UIImage(systemName: "gearshape"), for: .normal)
        newsEventsButton.setTitle("News events", for: .normal)
        newsEventsButton.setImage(UIImage(systemName: "calendar"), for: .normal)

        CinemaStyle.applyCard(to: screenNewsRow)
        screenNewsRow.backgroundColor = CinemaStyle.white
        screenNewsRow.layer.cornerRadius = CinemaStyle.radiusMedium
        screenNewsRow.layer.borderWidth = 0.5
        screenNewsRow.layer.borderColor = CinemaStyle.separator.cgColor
        screenNewsSwitch.onTintColor = CinemaStyle.accent
        screenNewsStatusLabel.font = .preferredFont(forTextStyle: .caption1)
        screenNewsStatusLabel.adjustsFontForContentSizeCategory = true
        screenNewsStatusLabel.textColor = CinemaStyle.secondaryText
        CinemaStyle.applyDarkButton(to: logoutButton)
        logoutButton.layer.cornerRadius = CinemaStyle.radiusMedium

        view.addSubview(profileTitleLabel)
        for item in [
            profileCard, purchasesButton, adminButton, screenNewsRow, newsEventsButton, logoutButton,
        ] {
            view.addSubview(item)
        }
        for item in [usernameValueLabel, emailValueLabel, accountPreferencesLabel] {
            profileCard.addSubview(item)
        }
        profileLayout.install(
            in: view, back: backButton,
            title: profileTitleLabel,
            card: profileCard,
            name: usernameValueLabel,
            email: emailValueLabel,
            preferences: accountPreferencesLabel,
            purchases: purchasesButton,
            admin: adminButton,
            news: screenNewsRow,
            events: newsEventsButton,
            logout: logoutButton
        )
    }

    private func createScreenNewsRow() -> UIStackView {
        let title = createFieldTitleLabel(text: "Screen news")
        screenNewsStatusLabel.font = .systemFont(ofSize: 12)
        screenNewsStatusLabel.textColor = .secondaryLabel
        screenNewsStatusLabel.numberOfLines = 0
        screenNewsStatusLabel.text = "Loading…"

        let labels = UIStackView(arrangedSubviews: [title, screenNewsStatusLabel])
        labels.axis = .vertical
        labels.spacing = 4

        screenNewsSwitch.isEnabled = false
        screenNewsSwitch.accessibilityLabel = "Screen news"
        screenNewsSwitch.addTarget(self, action: #selector(screenNewsChanged(_:)), for: .valueChanged)

        let row = UIStackView(arrangedSubviews: [labels, screenNewsSwitch])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        return row
    }

    // MARK: - Screen-news Subscription

    private func loadNewsScreen() {
        viewModel.requestNewsScreen(enabled: nil)
    }

    @objc private func screenNewsChanged(_ sender: UISwitch) {
        guard let confirmed = viewModel.state.confirmedNewsScreen, !viewModel.hasNewsRequest else {
            return
        }
        let wanted = sender.isOn
        // Keep displaying the last confirmed value until the server acknowledges the change.
        sender.setOn(confirmed, animated: true)
        viewModel.requestNewsScreen(enabled: wanted)
    }

    private func bindViewModel() {
        viewModel.onStateChange = { [weak self] state in self?.render(state, animated: true) }
        viewModel.onError = { [weak self] error, title in self?.presentMenuError(error, title: title) }
        viewModel.onUnreadNewsEventsChange = { [weak self] unread in
            self?.newsEventsCoordinator.updateUnread(unread)
        }
        newsEventsCoordinator.onRefreshUnread = { [weak self] in
            self?.viewModel.refreshUnreadNewsEvents()
        }
        render(viewModel.state, animated: false)
    }

    private func render(_ state: MenuViewModel.State, animated: Bool) {
        if let username = state.username {
            usernameValueLabel.text = username
        }
        if let email = state.email {
            emailValueLabel.text = email
        }
        if state.hasAvatarResult {
            imageView.image = state.avatarData.flatMap { UIImage(data: $0) }
        }
        screenNewsSwitch.setOn(
            state.confirmedNewsScreen ?? false, animated: animated && state.animateNewsChanges
        )
        screenNewsSwitch.isEnabled = state.isNewsScreenEnabled
        screenNewsStatusLabel.text = state.newsStatus
    }

    private func presentMenuError(_ error: Error, title: String = "Error!") {
        let appError = (error as? AppError) ?? .networkFailure(underlying: error)
        var message = ErrorHandler.message(for: appError)

        // Profile and settings requests may fail together. Do not attempt overlapping alerts.
        if let alert = presentedViewController as? UIAlertController {
            if let existing = alert.message, !existing.isEmpty, existing != message {
                message = existing + "\n" + message
            }
            switch appError {
            case .activationRequired(voucherActive: false) where alert.title != "Warning!":
                // Upgrade a plain error alert to the existing activation-action alert.
                let combinedMessage = message
                alert.dismiss(animated: false) { [weak self] in
                    self?.presentAlert(
                        withTitle: "Warning!",
                        message: combinedMessage,
                        action: .resendActivation
                    )
                }
            default:
                alert.message = message
            }
            return
        }

        switch appError {
        case .activationRequired(voucherActive: false):
            presentAlert(
                withTitle: "Warning!",
                message: message,
                action: .resendActivation
            )
        default:
            presentAlert(withTitle: title, message: message)
        }
    }

    private func createButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        stylePrimaryButton(button, fontSize: 15)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func stylePrimaryButton(_ button: UIButton, fontSize: CGFloat) {
        button.backgroundColor = .black
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(UIColor.white.withAlphaComponent(0.45), for: .disabled)
        button.tintColor = .white
        button.titleLabel?.font = .systemFont(ofSize: fontSize, weight: .semibold)
        button.layer.cornerRadius = 14
        button.layer.cornerCurve = .continuous
        button.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    }

    private func createProfileCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 1
        card.layer.borderColor = UIColor.separator.cgColor
        return card
    }

    private func createFieldTitleLabel(text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }

    private func createFieldValueLabel() -> UILabel {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14)
        label.numberOfLines = 0
        label.textColor = .label
        return label
    }

    private func createImageView() -> UIImageView {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.layer.cornerRadius = 12
        imageView.layer.masksToBounds = true
        imageView.backgroundColor = .tertiarySystemFill
        return imageView
    }

    // MARK: - Navigation

    @objc private func navigateBack() {
        dismiss(animated: true)
    }

    @objc private func navigateToPurchases() {
        performSegue(withIdentifier: "goto_mypurchases", sender: self)
    }

    @objc private func admin() {
        performSegue(withIdentifier: "goto_admin", sender: self)
    }

    @objc private func openNewsEvents() {
        newsEventsCoordinator.openFullList()
    }

    // MARK: - Cookie Handling

    private func loadCookies() {
        let cookieStorage = HTTPCookieStorage.shared
        let cookies = cookieStorage.cookies ?? []

        // Keep session cookie fetched for existing logout/session workflows, but not shown as a primary profile field.
        sessionCookieValue = cookies.first(where: { $0.name == "JSESSIONID" })?.value ?? ""
    }

    @objc private func logoutTapped(_: UIButton) {
        performLogout()
    }

    private func performLogout() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let deviceId = currentDeviceId()
            NSLog("deviceId ==> %@", deviceId)
            do {
                try await viewModel.logout()
                presentAlert(withTitle: "Logout Successful", message: "Bye!")
                clearCookies()
                // self.dismiss(animated: true, completion: nil)
            } catch let err as AppError {
                self.presentAlert(
                    withTitle: "Error!",
                    message: ErrorHandler.message(for: AppError.networkFailure(underlying: err))
                )
            }
        }
    }

    private func clearCookies() {
        viewModel.clearNewsScreen()
        // Logout cancels both News Events flows and the banner (no banner refresh).
        viewModel.clearUnreadNewsEvents()
        newsEventsCoordinator.cancelAll()

        let cookieStorage = HTTPCookieStorage.shared
        cookieStorage.cookies?.forEach { cookieStorage.deleteCookie($0) }

        viewModel.clearProfile()
        sessionCookieValue = ""

        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
        SecureStore.remove("X-Token")
        SecureStore.remove("JSESSIONID")
    }
}
