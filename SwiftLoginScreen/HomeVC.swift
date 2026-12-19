// HomeVC.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import CoreData
import SwiftyJSON
import UIKit
import WebKit

class HomeVC: UIViewController, UIViewControllerTransitioningDelegate, HasAppServices {
    // MARK: Lifecycle

    deinit { print(#function, "\(self)") }

    // MARK: Internal

    private let trendingSheet = TrendingSheetView()
    private let homeLayout = HomeLayout()
    private let bottomMenuBackground = UIView()
    private let bottomMenu = UIToolbar()
    private var isUpdatingAvailableHeight = false

    // MARK: - Trending state

    typealias TrendingMovie = HomeViewModel.TrendingMovie
    private lazy var viewModel = HomeViewModel(movies: .shared, locations: .shared)

    var imageView: UIImageView!
    var appServices: AppServices!

    override func viewDidLoad() {
        super.viewDidLoad()

        injectAppServicesIfNeeded()

        imageView = UIImageView()
        imageView.image = UIImage(named: "background1")
        view.addSubview(imageView)

        setupTrendingSectionUI()
        bindViewModel()
        fetchTrendingMovies(days: 10000)
        viewModel.warmImageCache()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if UserDefaults.standard.integer(forKey: "ISLOGGEDIN") != 1 {
            dismiss(animated: true)
            performSegue(withIdentifier: "goto_login", sender: self)
        }
    }

    private func setupBottomMenu() {
        // Capture the same storyboard items before removing them from the navigation item.
        let items =
            (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? [])
        precondition(!items.isEmpty, "Home's storyboard menu items must be loaded before moving them.")
        navigationItem.leftBarButtonItems = nil
        navigationItem.rightBarButtonItems = nil
        bottomMenuBackground.backgroundColor = CinemaStyle.surface
        bottomMenu.isTranslucent = false
        bottomMenu.barTintColor = CinemaStyle.surface
        bottomMenu.tintColor = CinemaStyle.text
        for item in items {
            (item.customView as? UIButton)?.setTitleColor(CinemaStyle.text, for: .normal)
        }
        // Flexible spaces are layout-only items, not new navigation actions.
        var spacedItems: [UIBarButtonItem] = []
        for (index, item) in items.enumerated() {
            if index > 0 {
                spacedItems.append(
                    UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
                )
            }
            spacedItems.append(item)
        }
        bottomMenu.setItems(spacedItems, animated: false)
        view.addSubview(bottomMenuBackground)
        view.addSubview(bottomMenu)
        homeLayout.installBottomMenu(
            bottomMenu, background: bottomMenuBackground, items: items, in: view
        )
    }

    private func setupHomeBackdrop() {
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        let shade = UIView()
        shade.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        view.addSubview(shade)

        let brand = UILabel()
        brand.text = "Cinema"
        brand.font = .preferredFont(forTextStyle: .title2)
        let city = UILabel()
        city.text = "Any city"
        city.font = .preferredFont(forTextStyle: .caption1)
        let heading = UILabel()
        heading.text = "The best movies.\nCloser than you think."
        heading.font = .preferredFont(forTextStyle: .title1)
        for label in [brand, city, heading] {
            label.textColor = .white
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        let masthead = UIStackView(arrangedSubviews: [brand, UIView(), city])
        let intro = UIStackView(arrangedSubviews: [masthead, heading])
        view.addSubview(intro)
        homeLayout.installBackdrop(
            in: view, image: imageView, shade: shade,
            intro: intro, masthead: masthead
        )
    }

    private func setupTrendingSectionUI() {
        setupHomeBackdrop()
        setupBottomMenu()
        view.addSubview(trendingSheet)
        homeLayout.installSheet(trendingSheet, above: bottomMenu, in: view)
        trendingSheet.onHeightChange = { [weak self] height in
            guard let self else { return }
            homeLayout.setSheetHeight(height)
            // The parent owns this constraint: resize the sheet before it measures its cells.
            view.layoutIfNeeded()
        }
        trendingSheet.onRetry = { [weak self] in self?.handleTrendingRetryTap() }
        trendingSheet.loadArtwork = { [weak self] url in
            guard let self else { throw CancellationError() }
            return try await appServices.images.getData(urlString: url, realmCache: true)
        }
    }

    private func bindViewModel() {
        viewModel.onStateChange = { [weak self] state in self?.trendingSheet.render(state) }
        trendingSheet.render(viewModel.state)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        homeLayout.updateBackdrop(in: view)
        guard
            !isUpdatingAvailableHeight,
            let height = homeLayout.availableHeight(in: view, above: bottomMenu)
        else { return }
        isUpdatingAvailableHeight = true
        defer { isUpdatingAvailableHeight = false }
        trendingSheet.updateAvailableHeight(height)
    }

    // MARK: - Navigation

    override func prepare(for segue: UIStoryboardSegue, sender _: Any?) {
        if segue.identifier == "goto_map" {
            viewModel.selectMapFlow()
        }
        if
            let identifier = segue.identifier,
            ["goto_map", "goto_movies", "goto_menu", "goto_login", "goto_webview"].contains(identifier) {
            segue.destination.modalPresentationStyle = .custom
        }
    }

    @IBAction func basket(_: UIButton) {
        guard !BasketDataManager.shared.basketItemsBySeatId.isEmpty else {
            presentAlert(withTitle: "Warning!", message: "No free seat(s) to be reserved!")
            return
        }
        let pvc = UIStoryboard(name: "Storyboard", bundle: nil).instantiateViewController(
            withIdentifier: "Basket"
        )
        pvc.modalPresentationStyle = .custom
        pvc.transitioningDelegate = self
        present(pvc, animated: true)
    }

    @IBAction func NearbyVenues(_: UIButton) {
        performSegue(withIdentifier: "goto_map", sender: self)
    }

    @IBAction func Navigation(_: UIButton) {
        let sheet = UIAlertController(
            title: "Action Sheet", message: "Choose an option!", preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.addAction(
            UIAlertAction(title: "Go to Menu", style: .default) { [weak self] _ in
                self?.performSegue(withIdentifier: "goto_menu", sender: self)
            }
        )
        sheet.addAction(
            UIAlertAction(title: "Go to Login Screen", style: .default) { [weak self] _ in
                UserDefaults.standard.set(0, forKey: "ISLOGGEDIN")
                self?.dismiss(animated: true)
                self?.performSegue(withIdentifier: "goto_login", sender: self)
            }
        )
        DispatchQueue.main.async {
            UIApplication.shared.keyWindow?.rootViewController?.present(sheet, animated: true)
        }
    }

    @IBAction func WebView(_: UIButton) {
        presentedViewController?.removeFromParent()
        performSegue(withIdentifier: "goto_webview", sender: self)
    }

    @IBAction func Movies(_: UIButton) {
        performSegue(withIdentifier: "goto_movies", sender: self)
    }

    // MARK: Private

    private var trendingMovies: [TrendingMovie] {
        viewModel.state.trendingMovies
    }

    private var isLoadingTrending: Bool {
        viewModel.state.isLoadingTrending
    }

    private var trendingErrorMessage: String? {
        viewModel.state.trendingErrorMessage
    }

    // MARK: - Trending actions

    @objc private func handleTrendingRetryTap() {
        guard !isLoadingTrending else { return }
        fetchTrendingMovies()
    }

    // MARK: - Trending data

    private func fetchTrendingMovies(days: Int? = nil) {
        guard appServices != nil else { return }
        // Preserve synchronous retry admission before the existing task starts.
        viewModel.beginTrendingLoad()
        Task { @MainActor [weak self] in
            guard let self else { return }
            await viewModel.loadTrending(days: days)
        }
    }

    // MARK: - Image loading

    private func loadImage(from url: URL, into imageView: UIImageView) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let data = try await appServices.images.getData(
                    urlString: url.absoluteString, realmCache: true
                )
                if let image = UIImage(data: data) {
                    imageView.image = image
                }
            } catch {
                let errorMsg: String =
                    if let appError = error as? AppError {
                        appError.userMessage
                    } else {
                        error.localizedDescription
                    }
                NSLog("HomeVC.loadImage: %@ url=%@", errorMsg, url.absoluteString)
            }
        }
    }
}
