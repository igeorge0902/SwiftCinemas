// VenueForMoviesVC.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

class VenueForMoviesVC: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate,
    UICollectionViewDelegateFlowLayout, UISearchResultsUpdating, UISearchBarDelegate, HasAppServices {
    // MARK: Lifecycle

    deinit {
        print(#function, "\(self)")
    }

    // MARK: Internal

    var appServices: AppServices!
    private lazy var viewModel = VenueForMoviesViewModel(
        venues: .shared, movies: .shared, locations: .shared
    )
    var venuesId: Int!
    var venues_picture: String!
    var locationId: Int!

    var tableData: [VenueMovieSelection] {
        viewModel.visibleRows
    }

    var searchController: UISearchController!

    var refreshControl: UIRefreshControl!
    var collectionView: UICollectionView!

    override func prepare(for segue: UIStoryboardSegue, sender _: Any?) {
        if
            segue.identifier == "goto_venues_details2",
            let indexPath = collectionView.indexPathsForSelectedItems?.first,
            tableData.indices.contains(indexPath.row) {
            viewModel.select(at: indexPath.row, locationId: locationId)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        injectAppServicesIfNeeded()
        view.backgroundColor = .systemGroupedBackground
        view.accessibilityIdentifier = "venueScreenings.screen"

        backButton = makeTopNavigationButton(
            title: "‹ Back", action: #selector(VenueForMoviesVC.navigateBack)
        )
        backButton.accessibilityIdentifier = "venueScreenings.back"
        view.addSubview(backButton)

        // Initialize and set up the search controller
        searchController = UISearchController(searchResultsController: nil)
        searchController.searchResultsUpdater = self
        searchController.searchBar.delegate = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search in Title and Description..."
        searchController.searchBar.accessibilityIdentifier = "venueScreenings.search"
        searchController.searchBar.autocapitalizationType = .none
        searchController.searchBar.searchBarStyle = .minimal
        searchController.searchBar.backgroundColor = .systemGroupedBackground
        definesPresentationContext = true
        searchController.searchBar.sizeToFit()

        let searchBarFrame = UIView(frame: .zero)
        searchBarFrame.backgroundColor = .systemGroupedBackground
        searchBarFrame.translatesAutoresizingMaskIntoConstraints = false
        searchBarFrame.addSubview(searchController.searchBar)
        view.addSubview(searchBarFrame)

        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)

        collectionView = UICollectionView(frame: CGRect.zero, collectionViewLayout: layout)
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.register(MovieCollectionViewCell.self, forCellWithReuseIdentifier: "CELL")
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.keyboardDismissMode = .onDrag
        collectionView.accessibilityIdentifier = "venueScreenings.list"
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.accessibilityIdentifier = "venueScreenings.status"

        view.addSubview(collectionView)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        searchController.searchBar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            backButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            backButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),

            searchBarFrame.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBarFrame.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            searchBarFrame.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 8),
            searchBarFrame.heightAnchor.constraint(equalToConstant: 44),

            searchController.searchBar.leadingAnchor.constraint(equalTo: searchBarFrame.leadingAnchor),
            searchController.searchBar.trailingAnchor.constraint(equalTo: searchBarFrame.trailingAnchor),
            searchController.searchBar.topAnchor.constraint(equalTo: searchBarFrame.topAnchor),
            searchController.searchBar.bottomAnchor.constraint(equalTo: searchBarFrame.bottomAnchor),

            collectionView.topAnchor.constraint(equalTo: searchBarFrame.bottomAnchor, constant: 6),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        viewModel.onStateChange = { [weak self] state in self?.render(state) }
        render(viewModel.state)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if locationId == nil {
            locationId = viewModel.selectedLocationId
        }
        addData()
        // self.addDatesData()
    }

    @objc func navigateBack() {
        dismiss(animated: true, completion: nil)
    }

    func addData() {
        viewModel.clearRows()

        Task { @MainActor [weak self] in
            guard let self else { return }
            await viewModel.load(locationId: locationId ?? 0)
        }
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.text = ""
        viewModel.setSearchText("")
    }

    func searchBarSearchButtonClicked(_: UISearchBar) {
        searchController.searchBar.resignFirstResponder()
    }

    func updateSearchResults(for searchController: UISearchController) {
        viewModel.setSearchText(searchController.searchBar.text ?? "")
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection _: Int) -> Int {
        tableData.count
    }

    func collectionView(
        _: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt _: IndexPath
    ) -> CGSize {
        guard let layout = collectionViewLayout as? UICollectionViewFlowLayout else {
            return CGSize(width: view.bounds.width - 24, height: 92)
        }
        let horizontalInsets = layout.sectionInset.left + layout.sectionInset.right
        return CGSize(width: max(0, collectionView.bounds.width - horizontalInsets), height: 92)
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath)
        -> UICollectionViewCell {
        let cell =
            collectionView.dequeueReusableCell(withReuseIdentifier: "CELL", for: indexPath)
                as! MovieCollectionViewCell

        let display = viewModel.displayRow(from: tableData[indexPath.row])
        cell.configureRedesign(
            title: display.title,
            category: display.categoryText,
            screeningDate: display.screeningDateText
        )
        cell.representedImagePath = display.imagePath
        cell.imageView.image = UIImage(systemName: "film")

        let imagePath = display.imagePath
        let urlString = URLManager.image(imagePath)

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let imgData = try await appServices.images.getData(urlString: urlString, realmCache: true)
                guard
                    let updatedCell = collectionView.cellForItem(at: indexPath) as? MovieCollectionViewCell,
                    updatedCell.representedImagePath == imagePath
                else { return }
                updatedCell.imageView.image = UIImage(data: imgData)
            } catch {
                NSLog("VenueForMoviesVC image: %@", error.localizedDescription)
            }
        }

        return cell
    }

    func collectionView(_: UICollectionView, didSelectItemAt _: IndexPath) {
        performSegue(withIdentifier: "goto_venues_details2", sender: self)
    }

    // MARK: Private

    private var backButton: UIButton!
    private let emptyLabel = UILabel()

    private func render(_ state: VenueForMoviesViewModel.State) {
        collectionView.reloadData()
        guard tableData.isEmpty else {
            collectionView.backgroundView = nil
            return
        }
        if state.isLoading {
            emptyLabel.text = "Loading screenings…"
        } else if state.error != nil {
            emptyLabel.text = "Unable to load screenings."
        } else if !state.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            emptyLabel.text = "No matching screenings."
        } else {
            emptyLabel.text = "No screenings available."
        }
        collectionView.backgroundView = emptyLabel
    }
}
