// VenuesVC.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import MapKit
import SwiftyJSON
import UIKit

class VenuesVC: UIViewController, UITableViewDataSource, UITableViewDelegate, HasAppServices {
    // MARK: Lifecycle

    deinit {
        adminPage = false
        print(#function, "\(self)")
    }

    // MARK: Internal

    var appServices: AppServices!
    private lazy var viewModel: VenuesViewModel = {
        injectAppServicesIfNeeded()
        return VenuesViewModel(venues: .shared, locations: .shared)
    }()

    var movieId: Int!
    var movieName: String!
    var selectLarge_picture: String!
    var selectDetails: String!
    var selectVenues_picture: String!
    var imdb: String!

    var bookingMovie: MovieDataModel?

    /// Old flow used mapViewPage global; keep equivalent as per-instance state.
    var openedFromMapFlow: Bool {
        get { viewModel.state.openedFromMapFlow }
        set { viewModel.setOpenedFromMapFlow(newValue) }
    }

    var tableData: [VenueModel] {
        viewModel.state.rows
    }

    var mapView: MKMapView?
    var handleMapSearchDelegate: HandleMapSearch?

    var tableView: UITableView!
    var detailsView: UIView!
    var detailsLabel: UILabel!
    var continueButton: UIButton!
    private let venuesLayout = VenuesLayout()

    override func prepare(for segue: UIStoryboardSegue, sender _: Any?) {
        if segue.identifier == "goto_venues_details" {
            if let bookingMovie {
                MoviesDataManager.shared.selectedMovie = bookingMovie
            }
            if let selectedVenueIndex, selectedVenueIndex < tableData.count {
                viewModel.commitVenue(at: selectedVenueIndex)
            } else if
                let indexPath = tableView?.indexPathForSelectedRow,
                indexPath.row < tableData.count {
                viewModel.commitVenue(at: indexPath.row)
            }
            (segue.destination as? VenuesDetailsVC)?.appServices = appServices
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        injectAppServicesIfNeeded()

        setupUI()
        viewModel.onStateChange = { [weak self] state in self?.render(state) }
        render(viewModel.state)

        NotificationCenter.default.addObserver(
            self, selector: #selector(navigateBack), name: NSNotification.Name(rawValue: "navigateBack"),
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        // Rebuild top nav button via shared helper so style/layout stays consistent on re-entry.
        setupBackButton()

        if let selectedMovie = bookingMovie ?? MoviesDataManager.shared.selectedMovie {
            movieId = selectedMovie.movieId
            movieName = selectedMovie.name
            selectLarge_picture = selectedMovie.largePicture
            selectDetails = selectedMovie.detail
            imdb = selectedMovie.imdbUrl
        }

        resetSelectionState()

        if isAdminFlow {
            addLocation()
        } else if isMapFlow {
            addLocation()
        } else {
            addData()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutUI()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        // Keep map caches while MapViewController is alive; it owns lifecycle reset.
        viewModel.leave(isMapFlow: isMapFlow)
    }

    @objc func navigateBack() {
        dismiss(animated: false, completion: nil)
    }

    func addData() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            await viewModel.load(movieId: movieId ?? 0)
        }
    }

    func addLocation() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            await viewModel.loadLocations()
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "CELL")
                ?? UITableViewCell(style: .subtitle, reuseIdentifier: "CELL")
        cell.contentConfiguration = nil
        cell.backgroundConfiguration = nil
        cell.automaticallyUpdatesBackgroundConfiguration = true
        cell.selectionStyle = .none
        cell.backgroundColor = CinemaStyle.VenueUIStyle.defaultRowBackground
        cell.contentView.backgroundColor = .clear
        cell.contentView.layer.cornerRadius = 0
        cell.contentView.layer.masksToBounds = false
        cell.tag = indexPath.row
        cell.accessoryView = nil
        cell.imageView?.image = nil
        cell.detailTextLabel?.numberOfLines = 1
        cell.accessibilityIdentifier = "venues.row.\(indexPath.row)"
        cell.accessibilityTraits.remove(.selected)
        cell.imageView?.layer.cornerRadius = CinemaStyle.VenueUIStyle.imageCornerRadius
        cell.imageView?.clipsToBounds = true

        if isAdminFlow || isMapFlow {
            sortVenueRowsForAdminFlows()

            let data_: Location? =
                if isAdminFlow {
                    viewModel.locationRows[indexPath.row]
                } else {
                    mapFlowRows[indexPath.row]
                }

            let currentTitle = data_?.title ?? ""
            let isSelected = currentTitle == adminSelectedVenueTitle
            let font = CinemaStyle.VenueUIStyle.adminRowFont
            let selectedFont = CinemaStyle.VenueUIStyle.selectedAdminRowFont
            let mutableAttributedString = NSMutableAttributedString(
                string: currentTitle,
                attributes: [.font: isSelected ? selectedFont : font, .foregroundColor: UIColor.label]
            )

            cell.textLabel?.attributedText = mutableAttributedString
            configureLocationDetail(cell, location: data_)
            cell.detailTextLabel?.font = CinemaStyle.VenueUIStyle.adminDetailFont
            cell.detailTextLabel?.lineBreakMode = .byTruncatingTail
            cell.detailTextLabel?.textColor = CinemaStyle.VenueUIStyle.detailText
            // Keep selection highlight on the whole row, including accessory area.
            applyRowSelectionBackground(cell, isSelected: isSelected)
            if isSelected {
                cell.accessibilityTraits.insert(.selected)
            }
            cell.accessoryType = .none
            cell.accessoryView = makeVenueAccessory(capacity: data_?.capacity)

        } else {
            let data = tableData[indexPath.row]
            let isSelected = selectedVenueIndex == indexPath.row

            var content = cell.defaultContentConfiguration()
            content.text = data.name
            content.secondaryText = data.address
            content.image = UIImage(systemName: "photo")
            content.textProperties.font = .preferredFont(forTextStyle: .headline)
            content.secondaryTextProperties.font = .preferredFont(forTextStyle: .subheadline)
            content.secondaryTextProperties.numberOfLines = 2
            content.textProperties.color = CinemaStyle.text
            content.secondaryTextProperties.color = CinemaStyle.secondaryText
            content.imageProperties.tintColor = CinemaStyle.secondaryText
            content.imageProperties.preferredSymbolConfiguration =
                UIImage.SymbolConfiguration(pointSize: VenuesLayout.Metrics.venueSymbolSize)
            content.imageProperties.cornerRadius = CinemaStyle.VenueUIStyle.imageCornerRadius
            content.imageProperties.maximumSize = VenuesLayout.Metrics.venueImageSize
            content.imageProperties.reservedLayoutSize = VenuesLayout.Metrics.venueImageSize
            content.imageToTextPadding = VenuesLayout.Metrics.imageTextPadding
            
            cell.contentConfiguration = content
            CinemaStyle.VenueUIStyle.applyBookingSelection(to: cell, isSelected: isSelected)
            
            let urlString = data.venuesPicture
            let venueId = data.venuesId

            Task { @MainActor [weak self, weak tableView] in
                guard let self, let tableView else { return }

                do {
                    let imgData = try await appServices.images.getData(
                        urlString: urlString,
                        realmCache: true
                    )

                    guard let image = UIImage(data: imgData) else {
                        NSLog("VenuesVC: Invalid image data for venue %@", "\(venueId)")
                        return
                    }

                    guard
                        tableData.indices.contains(indexPath.row),
                        tableData[indexPath.row].venuesId == venueId,
                        let updatedCell = tableView.cellForRow(at: indexPath),
                        updatedCell.tag == indexPath.row
                    else {
                        return
                    }

                    guard var content = updatedCell.contentConfiguration
                        as? UIListContentConfiguration else {
                        return
                    }

                    content.image = image
                    updatedCell.contentConfiguration = content

                } catch {
                    NSLog("VenuesVC cell image: %@", error.localizedDescription)
                }
            }
            
        }

        return cell
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        if isAdminFlow {
            viewModel.locationRows.count

        } else if isMapFlow {
            mapFlowRows.count
        } else {
            tableData.count
        }
    }

    func tableView(_: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if isAdminFlow {
            return adminRows(indexPath)
                ? VenuesLayout.Metrics.expandedAdminRowHeight : VenuesLayout.Metrics.compactRowHeight
        }
        if isMapFlow {
            return VenuesLayout.Metrics.compactRowHeight
        }
        return VenuesLayout.Metrics.standardVenueRowHeight
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        if isAdminFlow {
            viewModel.selectAdminLocation(at: indexPath.row)
            tableView.reloadData()

        } else if isMapFlow {
            let rows = mapFlowRows
            guard indexPath.row < rows.count else { return }
            let selectedVenue = rows[indexPath.row]
            let placemark = MKPlacemark(coordinate: selectedVenue.coordinate)
            handleMapSearchDelegate?.dropPinZoomIn(placemark: placemark)
            viewModel.selectMapLocation(selectedVenue)

            dismiss(animated: true, completion: nil)
        
        } else {
        
            let data = tableData[indexPath.row]
            let previousIndex = selectedVenueIndex
            viewModel.selectVenue(at: indexPath.row)
            detailsLabel.text = "📍 Venue: \(data.name)\n🏠 Address: \(data.address)"
            continueButton.isEnabled = true
            continueButton.accessibilityHint = nil
            continueButton.backgroundColor = CinemaStyle.trendingSurface

            if let previousIndex, previousIndex != indexPath.row {
                let previousPath = IndexPath(row: previousIndex, section: indexPath.section)

                if let cell = tableView.cellForRow(at: previousPath) {
                    CinemaStyle.VenueUIStyle.applyBookingSelection(to: cell, isSelected: false)
                }
            }

            if let cell = tableView.cellForRow(at: indexPath) {
                CinemaStyle.VenueUIStyle.applyBookingSelection(to: cell, isSelected: true)
            }

            tableView.deselectRow(at: indexPath, animated: false)
        }
    }

    // MARK: Private

    private var backButton: UIButton!
    private let statusLabel = UILabel()
    
    private var selectedVenueIndex: Int? {
        viewModel.state.selectedVenueIndex
    }

    private var adminSelectedVenueTitle: String? {
        viewModel.state.adminSelectedVenueTitle
    }

    private var adminVenueIds: Set<Int> {
        viewModel.state.expandedAdminVenueIds
    }

    private var hasConfiguredUI = false

    private var isAdminFlow: Bool {
        bookingMovie == nil && adminPage
    }

    private var isMapFlow: Bool {
        bookingMovie == nil && viewModel.isMapFlow
    }

    private var mapFlowRows: [Location] {
        viewModel.mapFlowRows
    }

    private func setupUI() {
        guard !hasConfiguredUI else { return }
        hasConfiguredUI = true
        view.backgroundColor = .systemGroupedBackground
        view.accessibilityIdentifier = "venues.list.screen"
        setupBackButton()
        setupTableView()
        setupDetailsView()
    }

    private func setupBackButton() {
        backButton =
            addTopNavigationButtons(
                [
                    (title: "‹ Back", action: #selector(VenuesVC.navigateBack)),
                ], topOffset: VenuesLayout.Metrics.topNavigationOffset
            ).first
        backButton.accessibilityIdentifier = "venues.list.back"
    }

    private func setupTableView() {
        tableView = UITableView(frame: .zero, style: .plain)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isScrollEnabled = true
        tableView.clipsToBounds = true
        tableView.separatorStyle = .singleLine
        tableView.tableFooterView = UIView(frame: .zero)
        tableView.backgroundColor = .secondarySystemGroupedBackground
        tableView.layer.cornerRadius = CinemaStyle.VenueUIStyle.tableCornerRadius
        tableView.accessibilityIdentifier = "venues.list.table"
        tableView.contentInset = VenuesLayout.Metrics.tableInsets
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = VenuesLayout.Metrics.compactRowHeight
        statusLabel.font = .preferredFont(forTextStyle: .body)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "venues.list.status"
        let longPress = UILongPressGestureRecognizer(
            target: self, action: #selector(handleAdminVenueLongPress(_:))
        )
        longPress.minimumPressDuration = 0.35
        tableView.addGestureRecognizer(longPress)
        view.addSubview(tableView)
    }

    @objc private func handleAdminVenueLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard
            gesture.state == .began,
            isAdminFlow,
            let tableView,
            let indexPath = tableView.indexPathForRow(at: gesture.location(in: tableView)),
            indexPath.row < viewModel.locationRows.count
        else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        toggleAdminVenue(at: indexPath)
    }

    func toggleAdminVenue(at indexPath: IndexPath) {
        guard isAdminFlow, indexPath.section == 0, indexPath.row < viewModel.locationRows.count else { return }
        let location = viewModel.locationRows[indexPath.row]

        tableView.beginUpdates()
        viewModel.toggleExpandedLocation(at: indexPath.row)
        if let cell = tableView.cellForRow(at: indexPath) {
            configureLocationDetail(cell, location: location)
        }
        tableView.endUpdates()
    }

    private func configureLocationDetail(_ cell: UITableViewCell, location: Location?) {
        let title = location?.title ?? ""
        let marker = title == (originalVenueName?.string ?? "") ? "(original)"
            : (title == adminSelectedVenueTitle ? "(new selection)" : "")
        let statusLine = marker.isEmpty ? "" : "\(marker) |"
        if let location, adminVenueIds.contains(location.locationId) {
            cell.detailTextLabel?.text = "\(statusLine)\ninfo: \(location.address)"
            cell.detailTextLabel?.numberOfLines = 3
        } else {
            cell.detailTextLabel?.text = statusLine
            cell.detailTextLabel?.numberOfLines = 1
        }
    }

    private func setupDetailsView() {
        detailsView = UIView(frame: .zero)
        CinemaStyle.applyCard(to: detailsView)

        detailsLabel = UILabel(frame: .zero)
        detailsLabel.textAlignment = .left
        detailsLabel.accessibilityIdentifier = "venues.list.selection"

        continueButton = UIButton(type: .system)
        continueButton.setTitle("Continue to Venue Details", for: .normal)
        continueButton.contentEdgeInsets = VenuesLayout.Metrics.buttonInsets
        continueButton.accessibilityIdentifier = "venues.list.continue"
        continueButton.addTarget(self, action: #selector(continueToVenueDetails), for: .touchUpInside)
        
        detailsLabel.font = .preferredFont(forTextStyle: .headline)
        detailsLabel.adjustsFontForContentSizeCategory = true
        detailsLabel.textColor = CinemaStyle.text
        detailsLabel.numberOfLines = 0
        
        CinemaStyle.applyDarkButton(to: continueButton)
        continueButton.backgroundColor = CinemaStyle.VenueUIStyle.disabledButtonBackground
        continueButton.accessibilityHint = "Select a venue first"

        detailsView.addSubview(detailsLabel)
        detailsView.addSubview(continueButton)
        
        detailsLabel.text = "Select a venue to see details here."
        continueButton.isEnabled = false
        
        view.addSubview(detailsView)
    }

    private func layoutUI() {
        layoutTopNavigationButtons(
            [backButton].compactMap(\.self), topOffset: VenuesLayout.Metrics.topNavigationOffset
        )
        venuesLayout.update(in: view, backButton: backButton,
                                  details: detailsView, label: detailsLabel,
                                  continueButton: continueButton, table: tableView,
                                  hidesDetails: isAdminFlow || isMapFlow)

    }

    private func render(_ state: VenuesViewModel.State) {
        tableView.reloadData()
        guard tableView.numberOfRows(inSection: 0) == 0 else {
            tableView.backgroundView = nil
            return
        }
        if state.isLoading {
            statusLabel.text = "Loading venues…"
        } else if state.error != nil {
            statusLabel.text = "Unable to load venues."
        } else {
            statusLabel.text = "No venues available."
        }
        tableView.backgroundView = statusLabel
    }

    private func resetSelectionState() {
        guard !isAdminFlow, !isMapFlow else { return }
        viewModel.resetSelection()
        detailsLabel.text = "Select a venue to see details here."
        continueButton?.isEnabled = false
        continueButton?.backgroundColor = CinemaStyle.VenueUIStyle.disabledButtonBackground
        continueButton?.accessibilityHint = "Select a venue first"
        tableView?.indexPathForSelectedRow.map { tableView?.deselectRow(at: $0, animated: false) }
    }

    @objc private func continueToVenueDetails() {
        guard let selectedVenueIndex, selectedVenueIndex < tableData.count else { return }
        let selectedIndexPath = IndexPath(row: selectedVenueIndex, section: 0)
        tableView.selectRow(at: selectedIndexPath, animated: false, scrollPosition: .none)
        performSegue(withIdentifier: "goto_venues_details", sender: self)
    }

    private func sortVenueRowsForAdminFlows() {
        viewModel.sortLocationRows()
    }

    private func adminRows(_ indexPath: IndexPath) -> Bool {
        guard isAdminFlow else { return false }
        sortVenueRowsForAdminFlows()
        guard indexPath.row < viewModel.locationRows.count else { return false }
        let location = viewModel.locationRows[indexPath.row]
        return adminVenueIds.contains(location.locationId)
    }

    private func applyRowSelectionBackground(_ cell: UITableViewCell, isSelected: Bool) {
        let background =
            isSelected ? CinemaStyle.VenueUIStyle.selectedRowBackground : CinemaStyle.VenueUIStyle.defaultRowBackground
        cell.backgroundColor = background
        cell.contentView.backgroundColor = .clear
    }

    private func makeVenueAccessory(capacity: Int?) -> UIView {
        let capacityLabel = UILabel()
        capacityLabel.text = "capacity \(capacity.map(String.init) ?? "n/a")"
        capacityLabel.font = CinemaStyle.VenueUIStyle.capacityFont
        capacityLabel.textColor = CinemaStyle.VenueUIStyle.accessoryText
        capacityLabel.backgroundColor = CinemaStyle.VenueUIStyle.accessoryChipBackground
        capacityLabel.layer.borderWidth = CinemaStyle.VenueUIStyle.capacityBorderWidth
        capacityLabel.layer.borderColor = CinemaStyle.VenueUIStyle.accessoryChipBorder.cgColor
        capacityLabel.layer.cornerRadius = CinemaStyle.VenueUIStyle.capacityCornerRadius
        capacityLabel.layer.masksToBounds = true
        capacityLabel.textAlignment = .center
        return venuesLayout.makeCapacityAccessory(with: capacityLabel)
    }
}

