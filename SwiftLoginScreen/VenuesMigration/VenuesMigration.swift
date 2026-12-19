// VenuesMigration.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import Combine
import MapKit
import SwiftUI
import SwiftyJSON
import UIKit

/// Review slice for Venues SwiftUI migration. Legacy UIViewController flow stays untouched.
enum VenuesMode {
    case standard
    case admin
    case map
}

enum VenuesFlowMode: String {
    case legacy
    case migration
    case ab
}

enum VenuesFeatureFlags {
    // MARK: Internal

    static let flowModeKey = "venues.flow.mode"
    static let abBucketKey = "venues.flow.ab.bucket"

    static var flowMode: VenuesFlowMode {
        let raw = UserDefaults.standard.string(forKey: flowModeKey) ?? VenuesFlowMode.migration.rawValue
        return VenuesFlowMode(rawValue: raw) ?? .legacy
    }

    static func setFlowMode(_ mode: VenuesFlowMode) {
        UserDefaults.standard.set(mode.rawValue, forKey: flowModeKey)
    }

    static func shouldUseMigration() -> Bool {
        switch flowMode {
        case .legacy:
            false
        case .migration:
            true
        case .ab:
            abBucket
        }
    }

    // MARK: Private

    private static var abBucket: Bool {
        if UserDefaults.standard.object(forKey: abBucketKey) == nil {
            UserDefaults.standard.set(Bool.random(), forKey: abBucketKey)
        }
        return UserDefaults.standard.bool(forKey: abBucketKey)
    }
}

struct VenuesInput {
    var movieId: Int
    var movieName: String
    var selectLargePicture: String
    var selectDetails: String
    var imdb: String
    var mode: VenuesMode

    /// Determines mode from manager-owned context.
    @MainActor static func fromManagerContext(
        movieId: Int,
        movieName: String,
        selectLargePicture: String,
        selectDetails: String,
        imdb: String
    ) -> VenuesInput {
        let mode: VenuesMode =
            if LocationsDataManager.shared.isVenuesFromMapFlow {
                .map
            } else {
                .standard
            }

        return VenuesInput(
            movieId: movieId,
            movieName: movieName,
            selectLargePicture: selectLargePicture,
            selectDetails: selectDetails,
            imdb: imdb,
            mode: mode
        )
    }
}

struct VenuesUnifiedItem: Identifiable, Equatable {
    let id: String
    let venuesId: Int?
    let locationId: Int?
    let name: String
    let address: String
    let venuesPicture: String?
    let screenScreenId: String?
    let coordinate: CLLocationCoordinate2D?

    static func == (lhs: VenuesUnifiedItem, rhs: VenuesUnifiedItem) -> Bool {
        lhs.id == rhs.id
    }
}

@MainActor
final class VenuesMigrationViewModel: ObservableObject {
    // MARK: Lifecycle

    init(input: VenuesInput, appServices: AppServices) {
        self.input = input
        mbooks = appServices.mbooks
        imageServices = appServices.images
        backObserver = NotificationCenter.default
            .publisher(for: NSNotification.Name(rawValue: "navigateBack"))
            .sink { [weak self] _ in
                self?.onDismiss?()
            }
    }

    deinit {
        //  backObserver?.cancel()
        //  LocationsDataManager.shared.isVenuesFromMapFlow = false
        //  LocationsDataManager.shared.locationsToDisplay = []
        //  LocationsDataManager.shared.locationsForMapPicker = []
    }

    // MARK: Internal

    @Published var venues: [VenuesUnifiedItem] = []
    @Published var locations: [Location] = []
    @Published var mapLocations: [Location] = []
    @Published var selectedVenue: VenuesUnifiedItem?
    @Published var selectedLocation: Location?
    @Published var mapRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 47.4979, longitude: 19.0402),
        span: MKCoordinateSpan(latitudeDelta: 0.4, longitudeDelta: 0.4)
    )

    let input: VenuesInput
    let imageServices: ImageResourceService
    var onDismiss: (() -> Void)?
    var onNavigateToDetails: ((VenuesUnifiedItem) -> Void)?

    var legacySelectedVenueName: String {
        (originalVenueName?.string as NSString?) as String? ?? ""
    }

    func loadInitialData() async {
        switch input.mode {
        case .standard:
            await loadVenues()
        case .admin, .map:
            await loadLocations()
        }
    }

    func loadVenues() async {
        venues.removeAll()

        do {
            let data = try await mbooks.venue(movieId: String(input.movieId))
            let json = try JSON(data: data)
            if let list = json["venues"].object as? NSArray {
                venues = list.compactMap { block in
                    guard let dict = block as? NSDictionary else { return nil }
                    let venuesId =
                        dict["venuesId"] as? Int
                            ?? (dict["venuesId"] as? String).flatMap(Int.init)
                    let locationId =
                        dict["locationId"] as? Int
                            ?? (dict["locationId"] as? String).flatMap(Int.init)
                    let screenId =
                        dict["screen_screenId"] as? String
                            ?? (dict["screen_screenId"] as? Int).map(String.init)
                    return VenuesUnifiedItem(
                        id: "venue-\(venuesId ?? -1)-\(locationId ?? -1)",
                        venuesId: venuesId,
                        locationId: locationId,
                        name: dict["name"] as? String ?? "",
                        address: dict["address"] as? String ?? "",
                        venuesPicture: dict["venues_picture"] as? String,
                        screenScreenId: screenId,
                        coordinate: nil
                    )
                }
            }
        } catch {
            NSLog("VenuesMigrationViewModel.loadVenues: %@", error.localizedDescription)
        }
    }

    func loadLocations() async {
        locations.removeAll()
        mapLocations.removeAll()

        do {
            let data = try await mbooks.locations()
            let json = try JSON(data: data)
            if let list = json["locations"].object as? NSArray {
                locations = list.compactMap { block in
                    guard let dict = block as? NSDictionary else { return nil }
                    return Location(json: JSON(dict))
                }
                locations.sort { ($0.title ?? "") < ($1.title ?? "") }

                LocationsDataManager.shared.locationsToDisplay = locations

                if input.mode == .map {
                    LocationsDataManager.shared.locationsForMapPicker = locations
                    mapLocations = LocationsDataManager.shared.locationsForMapPicker
                } else {
                    mapLocations = locations
                }

                let initialSelection = input.mode == .map ? mapLocations.first : locations.first
                if let first = initialSelection {
                    select(location: first, emitNotification: false)
                }
            }
        } catch {
            NSLog("VenuesMigrationViewModel.loadLocations: %@", error.localizedDescription)
        }
    }

    func select(venue: VenuesUnifiedItem) {
        selectedVenue = venue
    }

    func select(location: Location, emitNotification: Bool = true) {
        selectedLocation = location
        mapRegion = MKCoordinateRegion(
            center: location.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )

        guard emitNotification else { return }
        if input.mode == .admin {
            LocationsDataManager.shared.applySelection(
                location, notificationName: "newScreenVenueSelected"
            )
        } else if input.mode == .map {
            LocationsDataManager.shared.applySelection(
                location, notificationName: "screeningVenueSelected"
            )
        }
    }

    // MARK: Private

    private let mbooks: MbooksService
    private var backObserver: AnyCancellable?
}

struct VenuesMigrationView: View {
    // MARK: Internal

    @ObservedObject var viewModel: VenuesMigrationViewModel

    var body: some View {
        VStack(spacing: 0) {
            topBar

            switch viewModel.input.mode {
            case .standard:
                standardModeView
            case .admin:
                adminModeView
            case .map:
                mapModeView
            }
        }
        .background(Color(UIColor.systemGroupedBackground))
        .accessibilityIdentifier("venues.migration.screen")
        .task {
            await viewModel.loadInitialData()
        }
    }

    // MARK: Private

    private var topBar: some View {
        HStack {
            Button("‹ Back") {
                viewModel.onDismiss?()
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.black)
            .foregroundColor(.white)
            .cornerRadius(14)
            .accessibilityIdentifier("venues.migration.back")

            Spacer()
            Text(viewModel.input.movieName)
                .lineLimit(1)
                .font(.headline)
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color(UIColor.systemBackground))
    }

    // MARK: - Standard Mode

    // Layout: full-width list of venues (with pictures) on top,
    // details panel pinned to the bottom (horizontal split is REMOVED per spec).
    private var standardModeView: some View {
        VStack(spacing: 0) {
            List(viewModel.venues) { venue in
                Button {
                    viewModel.select(venue: venue)
                } label: {
                    VenuePictureRow(
                        venue: venue,
                        isSelected: viewModel.selectedVenue?.id == venue.id,
                        imageServices: viewModel.imageServices
                    )
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowSeparator(.hidden)
                .listRowBackground(Color(UIColor.systemBackground))
            }
            .listStyle(.plain)
            .background(Color(UIColor.systemBackground))
            .accessibilityIdentifier("venues.migration.list")

            Divider()

            // Details panel pinned at the bottom
            VStack(alignment: .leading, spacing: 6) {
                Text("Selected Venue Details")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let venue = viewModel.selectedVenue {
                    Text(venue.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(venue.address)
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("📍 Select a venue to see details")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Button {
                    if let venue = viewModel.selectedVenue {
                        viewModel.onNavigateToDetails?(venue)
                    }
                } label: {
                    Text("Continue to Venue Details")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .background(viewModel.selectedVenue == nil ? Color.gray.opacity(0.6) : Color.black)
                .foregroundColor(.white)
                .cornerRadius(14)
                .disabled(viewModel.selectedVenue == nil)
                .padding(.top, 6)
                .accessibilityIdentifier("venues.migration.continue")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(UIColor.secondarySystemBackground))
        }
    }

    // MARK: - Admin Mode

    private var adminModeView: some View {
        List(viewModel.locations, id: \.locationId) { location in
            Button {
                viewModel.select(location: location)
            } label: {
                VenueListRow(
                    title: location.title ?? "",
                    subtitle: location.address,
                    isSelected: (location.title ?? "") == viewModel.legacySelectedVenueName
                )
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
    }

    // MARK: - Map Mode

    private var mapModeView: some View {
        VStack(spacing: 0) {
            VenuesLegacyMapView(
                locations: viewModel.mapLocations,
                region: $viewModel.mapRegion,
                selectedLocation: $viewModel.selectedLocation,
                onSelect: { location in
                    viewModel.select(location: location)
                }
            )
            .frame(height: 300)

            Divider()

            List(viewModel.mapLocations, id: \.locationId) { location in
                Button {
                    viewModel.select(location: location)
                } label: {
                    VenueListRow(
                        title: location.title ?? "",
                        subtitle: location.address,
                        isSelected: (location.title ?? "") == (viewModel.selectedLocation?.title ?? "")
                    )
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
        }
    }
}

// MARK: - Shared list row components

/// Plain text row used by admin and map modes.
private struct VenueListRow: View {
    let title: String
    let subtitle: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(.primary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

/// Image + name row used by standard mode where venue pictures are available.
private struct VenuePictureRow: View {
    // MARK: Internal

    let venue: VenuesUnifiedItem
    let isSelected: Bool
    let imageServices: ImageResourceService

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.gray.opacity(0.2)
                        .overlay(Image(systemName: "photo").foregroundColor(.gray))
                }
            }
            .frame(width: 56, height: 56)
            .clipped()
            .cornerRadius(6)

            VStack(alignment: .leading, spacing: 3) {
                Text(venue.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                if !venue.address.isEmpty {
                    Text(venue.address)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 10)
        .background(Color(isSelected ? UIColor.tertiarySystemFill : UIColor.systemBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    Color(isSelected ? UIColor.label.withAlphaComponent(0.28) : UIColor.separator),
                    lineWidth: 1
                )
        )
        .cornerRadius(12)
        .contentShape(Rectangle())
        .task(id: venue.venuesPicture) {
            guard let pic = venue.venuesPicture, !pic.isEmpty else { return }
            do {
                let data = try await imageServices.getData(urlString: pic, realmCache: true)
                image = UIImage(data: data)
            } catch {
                NSLog("VenuePictureRow image load: %@", error.localizedDescription)
            }
        }
    }

    // MARK: Private

    @State private var image: UIImage? = nil
}

struct VenuesLegacyMapView: UIViewRepresentable {
    final class Coordinator: NSObject, MKMapViewDelegate {
        // MARK: Lifecycle

        init(parent: VenuesLegacyMapView) {
            self.parent = parent
        }

        // MARK: Internal

        var parent: VenuesLegacyMapView

        func mapView(_: MKMapView, didSelect view: MKAnnotationView) {
            guard let place = view.annotation as? Location else { return }
            parent.onSelect(place)
        }
    }

    let locations: [Location]
    @Binding var region: MKCoordinateRegion
    @Binding var selectedLocation: Location?

    let onSelect: (Location) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = false
        mapView.pointOfInterestFilter = .includingAll
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        mapView.removeAnnotations(mapView.annotations)
        mapView.addAnnotations(locations)
        mapView.setRegion(region, animated: true)

        if let selectedLocation {
            mapView.selectAnnotation(selectedLocation, animated: true)
        }

        context.coordinator.parent = self
    }
}

final class VenuesMigrationHostVC: UIViewController, HasAppServices {
    // MARK: Lifecycle

    init(input: VenuesInput, appServices: AppServices) {
        self.input = input
        self.appServices = appServices
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    var appServices: AppServices!

    override func viewDidLoad() {
        super.viewDidLoad()

        let viewModel = VenuesMigrationViewModel(input: input, appServices: appServices)
        viewModel.onDismiss = { [weak self] in
            self?.dismiss(animated: true)
        }

        viewModel.onNavigateToDetails = { [weak self] venue in
            guard let self else { return }
            presentVenuesDetails(for: venue)
        }

        let host = UIHostingController(rootView: VenuesMigrationView(viewModel: viewModel))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        host.didMove(toParent: self)
    }

    // MARK: Private

    private let input: VenuesInput

    private func presentVenuesDetails(for venue: VenuesUnifiedItem) {
        let storyboard = UIStoryboard(name: "Storyboard", bundle: nil)
        guard
            let detailsVC = storyboard.instantiateViewController(withIdentifier: "VenuesDetailsVC")
            as? VenuesDetailsVC
        else {
            return
        }
        detailsVC.appServices = appServices

        // Set properties from migration input
        detailsVC.movieId = input.movieId
        detailsVC.movieName = input.movieName
        detailsVC.movieDetails = input.selectDetails
        detailsVC.selectLargePicture = input.selectLargePicture
        detailsVC.iMDB = input.imdb

        // Set venue-specific properties from selected venue
        detailsVC.selectVenueId = venue.venuesId
        detailsVC.venueName = venue.name
        detailsVC.selectAddress = venue.address
        detailsVC.selectVenuesPicture = venue.venuesPicture
        detailsVC.screenScreenId = venue.screenScreenId
        detailsVC.locationId = venue.locationId ?? 0

        detailsVC.modalPresentationStyle = .fullScreen
        present(detailsVC, animated: true)
    }
}

enum VenuesMigrationFactory {
    static func make(input: VenuesInput, mode: VenuesMode, appServices: AppServices)
        -> UIViewController {
        var configuredInput = input
        configuredInput.mode = mode
        return VenuesMigrationHostVC(input: configuredInput, appServices: appServices)
    }

    /// Make controller using manager context.
    @MainActor static func makeFromManagerContext(
        movieId: Int,
        movieName: String,
        selectLargePicture: String,
        selectDetails: String,
        imdb: String,
        appServices: AppServices
    ) -> UIViewController {
        let input = VenuesInput.fromManagerContext(
            movieId: movieId,
            movieName: movieName,
            selectLargePicture: selectLargePicture,
            selectDetails: selectDetails,
            imdb: imdb
        )
        return VenuesMigrationHostVC(input: input, appServices: appServices)
    }
}
