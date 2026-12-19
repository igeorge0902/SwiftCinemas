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

    /// Explicit movie entry takes precedence over shared admin/map picker flags.
    /// Pickers leave this nil and retain their existing all-locations behavior.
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

        configureStaticUIIfNeeded()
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
        layoutStaticUI()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        // Keep map caches while MapViewController is alive; it owns lifecycle reset.
        viewModel.leave(isMapFlow: isMapFlow)
    }

    @objc func navigateBack() {
        dismiss(animated: false, completion: nil)
    }

    @objc func navigateToVenue(button _: UIButton, event _: UIEvent) {
        performSegue(withIdentifier: "goto_venues_details", sender: self)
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
        cell.selectionStyle = .none
        cell.backgroundColor = VenueUIStyle.defaultRowBackground
        cell.contentView.backgroundColor = VenueUIStyle.defaultRowBackground
        cell.contentView.layer.cornerRadius = 0
        cell.contentView.layer.masksToBounds = false
        cell.tag = indexPath.row
        cell.accessoryView = nil
        cell.imageView?.image = nil
        cell.detailTextLabel?.numberOfLines = 1
        cell.accessibilityIdentifier = "venues.row.\(indexPath.row)"
        cell.accessibilityTraits.remove(.selected)
        cell.imageView?.layer.cornerRadius = 8
        cell.imageView?.clipsToBounds = true

        if isAdminFlow || isMapFlow {
            sortVenueRowsForAdminFlows()

            let data_: Location? =
                if isMapFlow {
                    mapFlowRows[indexPath.row]
                } else {
                    viewModel.locationRows[indexPath.row]
                }

            var s = ""
            if originalVenueName != nil {
                s = (originalVenueName.string as NSString) as String
            }

            let currentTitle = data_?.title ?? ""
            let isOriginal = currentTitle == s
            let isSelected = currentTitle == adminSelectedVenueTitle
            let font = UIFont.systemFont(ofSize: 14)
            let selectedFont = UIFont.systemFont(ofSize: 14, weight: .semibold)
            let mutableAttributedString = NSMutableAttributedString(
                string: currentTitle,
                attributes: [.font: isSelected ? selectedFont : font, .foregroundColor: UIColor.label]
            )

            cell.textLabel?.attributedText = mutableAttributedString
            let marker = isOriginal ? "(original)" : (isSelected ? "(new selection)" : "")
            let statusLine = marker.isEmpty ? "" : "\(marker) |"
            if let data_, expandedAdminVenueIds.contains(data_.locationId) {
                cell.detailTextLabel?.text = "\(statusLine)\ninfo: \(data_.address)"
                cell.detailTextLabel?.numberOfLines = 3
            } else {
                cell.detailTextLabel?.text = statusLine
                cell.detailTextLabel?.numberOfLines = 1
            }
            cell.detailTextLabel?.font = .systemFont(ofSize: 12)
            cell.detailTextLabel?.lineBreakMode = .byTruncatingTail
            cell.detailTextLabel?.textColor = VenueUIStyle.detailText
            // Keep selection highlight on the whole row, including accessory area.
            applyRowSelectionBackground(cell, isSelected: isSelected)
            if isSelected {
                cell.accessibilityTraits.insert(.selected)
            }
            cell.accessoryType = .none
            cell.accessoryView = makeVenueAccessory(capacity: data_?.capacity, isSelected: isSelected)

        } else {
            // TableData.sort { ($0.title ?? "") < ($1.title ?? "")}
            let data = tableData[indexPath.row]
            cell.imageView?.image = UIImage(systemName: "photo")

            let myTextAttribute = [
                convertFromNSAttributedStringKey(NSAttributedString.Key.font): UIFont.systemFont(
                    ofSize: 14, weight: .semibold
                ),
            ]
            let detailText = NSMutableAttributedString(
                string: data.name,
                attributes: convertToOptionalNSAttributedStringKeyDictionary(myTextAttribute)
            )

            cell.textLabel?.attributedText = detailText
            cell.detailTextLabel?.text = data.address
            cell.detailTextLabel?.font = .systemFont(ofSize: 12)
            cell.detailTextLabel?.textColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            let isSelected = selectedVenueIndex == indexPath.row
            applyRowSelectionBackground(cell, isSelected: isSelected)
            if isSelected {
                cell.accessibilityTraits.insert(.selected)
            }

            let urlString = URLManager.image(data.venuesPicture)

            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let imgData = try await appServices.images.getData(urlString: urlString, realmCache: true)
                    let image = UIImage(data: imgData)
                    if
                        tableData.indices.contains(indexPath.row),
                        tableData[indexPath.row].venuesId == data.venuesId,
                        let updatedCell = tableView.cellForRow(at: indexPath) {
                        guard updatedCell.tag == indexPath.row else { return }
                        updatedCell.imageView?.image = image
                        updatedCell.setNeedsLayout()
                    }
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
            return isExpandedAdminRow(indexPath) ? expandedAdminRowHeight : compactRowHeight
        }
        if isMapFlow {
            return compactRowHeight
        }
        return standardVenueRowHeight
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        if isAdminFlow, tableData.isEmpty {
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
            viewModel.selectVenue(at: indexPath.row)
            detailsLabel.text = "📍 Venue: \(data.name)\n🏠 Address: \(data.address)"
            continueButton.isEnabled = true
            continueButton.backgroundColor = .black
            tableView.reloadData()
        }
    }

    // MARK: Private

    private enum VenueUIStyle {
        static let selectedRowBackground = UIColor.tertiarySystemFill
        static let defaultRowBackground = UIColor.secondarySystemGroupedBackground
        static let accessoryChipBackground = UIColor.tertiarySystemFill
        static let accessoryChipBorder = UIColor.separator
        static let accessoryText = UIColor.secondaryLabel
        static let detailText = UIColor.secondaryLabel
        static let disabledButtonBackground = UIColor.systemGray
    }

    private let compactRowHeight: CGFloat = 60
    private let expandedAdminRowHeight: CGFloat = 94
    private let standardVenueRowHeight: CGFloat = 94

    private var backButton: UIButton!
    private let statusLabel = UILabel()
    private var selectedVenueIndex: Int? {
        viewModel.state.selectedVenueIndex
    }

    private var adminSelectedVenueTitle: String? {
        viewModel.state.adminSelectedVenueTitle
    }

    private var expandedAdminVenueIds: Set<Int> {
        viewModel.state.expandedAdminVenueIds
    }

    private var hasConfiguredStaticUI = false

    private var isAdminFlow: Bool {
        bookingMovie == nil && adminPage
    }

    private var isMapFlow: Bool {
        bookingMovie == nil && viewModel.isMapFlow
    }

    private var mapFlowRows: [Location] {
        viewModel.mapFlowRows
    }

    private func configureStaticUIIfNeeded() {
        guard !hasConfiguredStaticUI else { return }
        hasConfiguredStaticUI = true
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
                ], topOffset: 12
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
        tableView.layer.cornerRadius = 14
        tableView.accessibilityIdentifier = "venues.list.table"
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 2, right: 0)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = compactRowHeight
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
        viewModel.toggleExpandedLocation(at: indexPath.row)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        tableView.reloadRows(at: [indexPath], with: .none)
    }

    private func setupDetailsView() {
        detailsView = UIView(frame: .zero)
        detailsView.backgroundColor = .secondarySystemGroupedBackground
        detailsView.layer.cornerRadius = 14

        detailsLabel = UILabel(frame: .zero)
        detailsLabel.numberOfLines = 0
        detailsLabel.textAlignment = .left
        detailsLabel.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        detailsLabel.textColor = .label
        detailsLabel.text = "Select a venue to see details here."
        detailsLabel.accessibilityIdentifier = "venues.list.selection"

        continueButton = UIButton(type: .system)
        continueButton.setTitle("Continue to Venue Details", for: .normal)
        continueButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        continueButton.setTitleColor(.white, for: .normal)
        continueButton.backgroundColor = VenueUIStyle.disabledButtonBackground
        continueButton.layer.cornerRadius = 14
        continueButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        continueButton.isEnabled = false
        continueButton.accessibilityIdentifier = "venues.list.continue"
        continueButton.addTarget(self, action: #selector(continueToVenueDetails), for: .touchUpInside)

        detailsView.addSubview(detailsLabel)
        detailsView.addSubview(continueButton)
        view.addSubview(detailsView)
    }

    private func layoutStaticUI() {
        let safeBottom = max(view.safeAreaInsets.bottom, 12)
        layoutTopNavigationButtons([backButton].compactMap(\.self), topOffset: 12)

        let detailsHeight: CGFloat = (isAdminFlow || isMapFlow) ? 0 : 170
        if detailsHeight > 0 {
            detailsView.isHidden = false
            detailsView.frame = CGRect(
                x: 12,
                y: view.bounds.height - detailsHeight - safeBottom,
                width: max(0, view.bounds.width - 24),
                height: detailsHeight + safeBottom
            )
            detailsLabel.frame = CGRect(x: 16, y: 14, width: detailsView.bounds.width - 32, height: 78)
            continueButton.frame = CGRect(
                x: 16, y: detailsLabel.frame.maxY + 10, width: detailsView.bounds.width - 32, height: 46
            )
        } else {
            detailsView.isHidden = true
        }

        let tableTop = backButton.frame.maxY + 12
        let tableBottom =
            detailsView.isHidden ? (safeBottom + 8) : (view.bounds.height - detailsView.frame.minY + 10)
        tableView.frame = CGRect(
            x: 12,
            y: tableTop,
            width: max(0, view.bounds.width - 24),
            height: max(0, view.bounds.height - tableTop - tableBottom)
        )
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
        continueButton?.backgroundColor = VenueUIStyle.disabledButtonBackground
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

    private func isExpandedAdminRow(_ indexPath: IndexPath) -> Bool {
        guard isAdminFlow else { return false }
        sortVenueRowsForAdminFlows()
        guard indexPath.row < viewModel.locationRows.count else { return false }
        let location = viewModel.locationRows[indexPath.row]
        return expandedAdminVenueIds.contains(location.locationId)
    }

    private func applyRowSelectionBackground(_ cell: UITableViewCell, isSelected: Bool) {
        let background =
            isSelected ? VenueUIStyle.selectedRowBackground : VenueUIStyle.defaultRowBackground
        cell.backgroundColor = background
        cell.contentView.backgroundColor = background
    }

    private func makeVenueAccessory(capacity: Int?, isSelected: Bool) -> UIView {
        let capacityLabel = UILabel()
        capacityLabel.text = "capacity \(capacity.map(String.init) ?? "n/a")"
        capacityLabel.font = .systemFont(ofSize: 10, weight: .regular)
        capacityLabel.textColor = VenueUIStyle.accessoryText
        capacityLabel.backgroundColor = VenueUIStyle.accessoryChipBackground
        capacityLabel.layer.borderWidth = 1
        capacityLabel.layer.borderColor = VenueUIStyle.accessoryChipBorder.cgColor
        capacityLabel.layer.cornerRadius = 10
        capacityLabel.layer.masksToBounds = true
        capacityLabel.textAlignment = .center
        capacityLabel.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView(frame: CGRect(x: 0, y: 0, width: 108, height: 24))
        container.backgroundColor =
            isSelected ? VenueUIStyle.selectedRowBackground : VenueUIStyle.defaultRowBackground
        container.addSubview(capacityLabel)

        NSLayoutConstraint.activate([
            capacityLabel.heightAnchor.constraint(equalToConstant: 20),
            capacityLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 84),
            capacityLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            capacityLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        return container
    }
}

/// Helper function inserted by Swift 4.2 migrator.
private func convertFromNSAttributedStringKey(_ input: NSAttributedString.Key) -> String {
    input.rawValue
}

/// Helper function inserted by Swift 4.2 migrator.
private func convertToOptionalNSAttributedStringKeyDictionary(_ input: [String: Any]?)
    -> [NSAttributedString.Key: Any]? {
    guard let input else { return nil }
    return Dictionary(
        uniqueKeysWithValues: input.map { key, value in (NSAttributedString.Key(rawValue: key), value) }
    )
}
