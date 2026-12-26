@testable import SwiftCinemas
import SwiftyJSON
import UIKit
import XCTest

@MainActor
final class UIRefinementTests: XCTestCase {
    func testAdminVenueExpansionUpdatesVisibleCellWithoutReplacingIt() throws {
        let locations = LocationsDataManager.shared
        let previousRows = locations.locationsToDisplay
        let previousAdminPage = adminPage
        let previousOriginalName = originalVenueName
        defer {
            locations.locationsToDisplay = previousRows
            adminPage = previousAdminPage
            originalVenueName = previousOriginalName
        }

        locations.locationsToDisplay = [
            try XCTUnwrap(Location(json: JSON([
                "locationId": 1, "name": "First", "address": "Main Street",
                "latitude": 0, "longitude": 0,
            ]))),
        ]
        adminPage = true
        originalVenueName = NSAttributedString(string: "First")
        try autoreleasepool {
            let screen = VenuesVC()
            screen.loadViewIfNeeded()
            let table = try XCTUnwrap(screen.tableView)
            table.frame = CGRect(x: 0, y: 0, width: 320, height: 400)
            table.reloadData()
            table.layoutIfNeeded()
            let indexPath = IndexPath(row: 0, section: 0)
            let cell = try XCTUnwrap(table.cellForRow(at: indexPath))
            XCTAssertEqual(cell.detailTextLabel?.text, "(original) |")
            XCTAssertEqual(screen.tableView(table, heightForRowAt: indexPath), 60)

            UIView.performWithoutAnimation {
                screen.toggleAdminVenue(at: indexPath)
                table.layoutIfNeeded()
            }
            XCTAssertTrue(table.cellForRow(at: indexPath) === cell)
            XCTAssertEqual(cell.detailTextLabel?.text, "(original) |\ninfo: Main Street")
            XCTAssertEqual(screen.tableView(table, heightForRowAt: indexPath), 94)

            UIView.performWithoutAnimation {
                screen.toggleAdminVenue(at: indexPath)
                table.layoutIfNeeded()
            }
            XCTAssertTrue(table.cellForRow(at: indexPath) === cell)
            XCTAssertEqual(cell.detailTextLabel?.text, "(original) |")
            XCTAssertEqual(screen.tableView(table, heightForRowAt: indexPath), 60)
        }
    }

    func testAdminVenueSelectionKeepsRowAndAccessoryBackgroundsUniform() throws {
        let locations = LocationsDataManager.shared
        let previousRows = locations.locationsToDisplay
        let previousLocation = locations.selectedLocation
        let previousLocationId = locations.selectedLocationId
        let previousMap = locations.activeMapView
        let previousAdminPage = adminPage
        let previousOriginalName = originalVenueName
        defer {
            locations.locationsToDisplay = previousRows
            locations.selectedLocation = previousLocation
            locations.selectedLocationId = previousLocationId
            locations.activeMapView = previousMap
            adminPage = previousAdminPage
            originalVenueName = previousOriginalName
        }

        locations.activeMapView = nil
        locations.locationsToDisplay = try [
            XCTUnwrap(Location(json: JSON(["locationId": 1, "name": "First", "latitude": 0, "longitude": 0]))),
            XCTUnwrap(Location(json: JSON(["locationId": 2, "name": "Second", "latitude": 0, "longitude": 0]))),
        ]
        adminPage = true
        originalVenueName = nil
        try autoreleasepool {
            let screen = VenuesVC()
            screen.loadViewIfNeeded()
            let table = try XCTUnwrap(screen.tableView)
            let first = IndexPath(row: 0, section: 0)
            let second = IndexPath(row: 1, section: 0)

            screen.tableView(table, didSelectRowAt: first)
            screen.tableView(table, didSelectRowAt: second)
            let unselected = screen.tableView(table, cellForRowAt: first)
            let selected = screen.tableView(table, cellForRowAt: second)
            XCTAssertEqual(unselected.backgroundColor, CinemaStyle.VenueUIStyle.defaultRowBackground)
            XCTAssertEqual(selected.backgroundColor, CinemaStyle.VenueUIStyle.selectedRowBackground)
            XCTAssertFalse(unselected.accessibilityTraits.contains(.selected))
            XCTAssertTrue(selected.accessibilityTraits.contains(.selected))
            for cell in [unselected, selected] {
                XCTAssertEqual(cell.contentView.backgroundColor, .clear)
                let accessory = try XCTUnwrap(cell.accessoryView)
                XCTAssertEqual(accessory.backgroundColor, .clear)
                XCTAssertNotNil(accessory.subviews.first { $0 is UILabel })
            }
        }
    }

    func testVenueBookingSelectionMovesBetweenRowsWithoutLosingContent() throws {
        let first = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let second = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        var content = first.defaultContentConfiguration()
        content.text = "First venue"
        content.image = UIImage(systemName: "photo")
        first.contentConfiguration = content

        CinemaStyle.VenueUIStyle.applyBookingSelection(to: first, isSelected: true)
        XCTAssertEqual(first.backgroundConfiguration?.backgroundColor, CinemaStyle.selectedSurface)
        XCTAssertEqual(first.backgroundConfiguration?.strokeColor, CinemaStyle.accent)
        XCTAssertEqual(first.accessoryType, .checkmark)
        XCTAssertTrue(first.accessibilityTraits.contains(.selected))
        XCTAssertFalse(first.automaticallyUpdatesBackgroundConfiguration)

        CinemaStyle.VenueUIStyle.applyBookingSelection(to: first, isSelected: false)
        CinemaStyle.VenueUIStyle.applyBookingSelection(to: second, isSelected: true)
        XCTAssertEqual(first.backgroundConfiguration?.backgroundColor, CinemaStyle.white)
        XCTAssertEqual(first.backgroundConfiguration?.strokeColor, CinemaStyle.separator)
        XCTAssertEqual(first.contentView.backgroundColor, .clear)
        XCTAssertEqual(first.accessoryType, .disclosureIndicator)
        XCTAssertFalse(first.accessibilityTraits.contains(.selected))
        XCTAssertEqual(second.backgroundConfiguration?.backgroundColor, CinemaStyle.selectedSurface)
        XCTAssertEqual(second.accessoryType, .checkmark)
        let preserved = try XCTUnwrap(first.contentConfiguration as? UIListContentConfiguration)
        XCTAssertEqual(preserved.text, "First venue")
        XCTAssertNotNil(preserved.image)
    }

    func testTopNavigationTracksSafeAreaChangesAndKeepsContentBelow() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let controller = UIViewController()
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        let back = UIButton(type: .system)
        let action = UIButton(type: .system)
        let content = UIView()
        [back, action, content].forEach { controller.view.addSubview($0) }
        let layout = TopNavigationLayout()
        layout.install([back, action], in: controller.view, topOffset: 12)
        layout.installContent(content, below: back, in: controller.view)

        for inset in [CGFloat(0), 60, 20] {
            controller.additionalSafeAreaInsets.top = inset
            controller.view.setNeedsLayout()
            window.layoutIfNeeded()
            controller.view.layoutIfNeeded()
            XCTAssertEqual(back.frame.minY, controller.view.safeAreaLayoutGuide.layoutFrame.minY + 12, accuracy: 1)
            XCTAssertEqual(action.frame.minY, back.frame.minY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(back.frame.height, 44)
            XCTAssertGreaterThanOrEqual(content.frame.minY, back.frame.maxY)
        }
    }

    func testMoviesLayoutKeepsSearchAndCategoriesBelowSafeNavigation() {
        let parent = UIView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let back = UIButton(type: .system)
        let searchFrame = UIView()
        let search = UISearchBar()
        let categories = UIView()
        let table = UIView()
        [back, searchFrame, categories, table].forEach { parent.addSubview($0) }
        searchFrame.addSubview(search)
        let layout = TopNavigationLayout()
        layout.install([back], in: parent)
        layout.installMovies(searchFrame: searchFrame, searchBar: search, categories: categories,
                             table: table, below: back, in: parent)
        parent.layoutIfNeeded()
        XCTAssertGreaterThanOrEqual(back.frame.minY, parent.safeAreaLayoutGuide.layoutFrame.minY)
        XCTAssertGreaterThan(searchFrame.frame.minY, back.frame.maxY)
        XCTAssertGreaterThan(categories.frame.minY, searchFrame.frame.maxY)
        XCTAssertEqual(table.frame.minY, categories.frame.maxY, accuracy: 1)
    }

    func testVenueScreeningsFilterUsesTitleAndDescriptionWithoutChangingOrder() throws {
        let venue = try XCTUnwrap(VenueSelectionVenue(json: JSON([
            "venuesId": 7, "name": "Cinema", "address": "Main Street",
        ])))
        func row(_ id: Int, _ title: String, _ detail: String) -> VenueMovieSelection {
            VenueMovieSelection(
                movie: Movie(movieId: id, movieIdString: String(id), name: title,
                             detail: detail, largePicture: "", imdbUrl: ""),
                venue: venue, category: nil, screeningDate: nil
            )
        }
        let rows = [row(1, "The Moon", "Drama"), row(2, "Sunrise", "Journey to the moon")]
        XCTAssertEqual(VenueForMoviesViewModel.filter(rows, searchText: "  MOON ").map(\.movie.movieId), [1, 2])
        XCTAssertEqual(VenueForMoviesViewModel.filter(rows, searchText: "journey").map(\.movie.movieId), [2])
        XCTAssertTrue(VenueForMoviesViewModel.filter(rows, searchText: "missing").isEmpty)
        XCTAssertEqual(VenueForMoviesViewModel.filter(rows, searchText: " \n ").map(\.movie.movieId), [1, 2])
    }

    func testRefundArmingHasDistinctVisualAndAccessibilityState() {
        let cell = PurchaseRowCell(style: .default, reuseIdentifier: "purchase")
        cell.setRefundArmed(true)
        XCTAssertTrue(cell.isAccessibilityElement)
        XCTAssertTrue(cell.accessibilityTraits.contains(.selected))
        XCTAssertEqual(cell.pillLabel.backgroundColor, .label)
        XCTAssertEqual(cell.pillLabel.textColor, .systemBackground)

        cell.setRefundArmed(false)
        XCTAssertFalse(cell.accessibilityTraits.contains(.selected))
        XCTAssertEqual(cell.pillLabel.textColor, .secondaryLabel)
    }

    func testPurchaseReuseClearsArmedStateAndPoster() {
        let cell = PurchaseRowCell(style: .default, reuseIdentifier: "purchase")
        cell.movieImageView.image = UIImage(systemName: "film")
        cell.setRefundArmed(true)
        cell.prepareForReuse()
        XCTAssertFalse(cell.accessibilityTraits.contains(.selected))
        XCTAssertNil(cell.movieImageView.image)
    }

    func testPurchaseRowSelfSizesForLongContentAndAccessibilityText() {
        let host = UIViewController()
        let child = UIViewController()
        host.addChild(child)
        host.view.addSubview(child.view)
        child.didMove(toParent: host)
        child.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        let cell = PurchaseRowCell(style: .default, reuseIdentifier: "purchase")
        child.view.addSubview(cell)
        cell.titleText.text = String(repeating: "A long movie title ", count: 4)
        cell.subtitleLabel.text = "2026-12-09 19:30"
        cell.refundLabel.text = "Swipe left to refund"
        cell.pillLabel.text = "REFUND"
        cell.setRefundArmed(true)
        let height = cell.contentView.systemLayoutSizeFitting(
            CGSize(width: 296, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        XCTAssertGreaterThan(height, 122)
        XCTAssertTrue(cell.titleText.adjustsFontForContentSizeCategory)
        XCTAssertEqual(cell.titleText.numberOfLines, 0)
    }

    func testEventsListPreservesMetadataSelectionAndMarkAllGuard() throws {
        let controller = NewsEventsListViewController(filter: nil, showsMarkAll: true)
        controller.render(state(unread: true))
        controller.loadViewIfNeeded()
        let table = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UITableView }.first)
        let index = IndexPath(row: 0, section: 0)
        let unreadCell = controller.tableView(table, cellForRowAt: index)
        let unread = try XCTUnwrap(unreadCell.contentConfiguration as? UIListContentConfiguration)
        let markAll = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UIButton }.first {
            $0.accessibilityIdentifier == "newsEvents.list.markAllRead"
        })
        XCTAssertEqual(unreadCell.accessibilityIdentifier, "newsEvents.cell.42")
        XCTAssertTrue(unread.secondaryAttributedText?.string.hasPrefix("Unread · ") == true)
        XCTAssertEqual(unread.textProperties.numberOfLines, 0)
        XCTAssertTrue(markAll.isEnabled)
        controller.setMarkingAll(true)
        XCTAssertFalse(markAll.isEnabled)

        var selectedID: Int?
        controller.onSelectEvent = { selectedID = $0 }
        controller.tableView(table, didSelectRowAt: index)
        XCTAssertEqual(selectedID, 42)

        controller.render(state(unread: false))
        let readCell = controller.tableView(table, cellForRowAt: index)
        let read = try XCTUnwrap(readCell.contentConfiguration as? UIListContentConfiguration)
        XCTAssertNil(read.secondaryAttributedText)
        XCTAssertFalse(read.secondaryText?.hasPrefix("Unread") ?? true)
        XCTAssertFalse(markAll.isEnabled)
    }

    func testSummaryPreservesTypeNavigationAndHeightCap() throws {
        let controller = NewsEventsSummaryViewController(windowHeight: 852)
        controller.render(state(unread: true))
        let row = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UIButton }.first {
            $0.accessibilityIdentifier == "newsEvents.typeRow.created"
        })
        XCTAssertEqual(row.configuration?.title, "Added (1)")
        XCTAssertEqual(row.configuration?.subtitle, "1 unread")
        var selected: NewsEventType?
        controller.onSelectType = { selected = $0 }
        row.sendActions(for: .touchUpInside)
        XCTAssertEqual(selected, .created)
        XCTAssertEqual(NewsEventsSummaryViewController.maxPanelHeight(windowHeight: 852), 213)
        controller.render(state(unread: false))
        let updated = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UIButton }.first {
            $0.accessibilityIdentifier == "newsEvents.typeRow.created"
        })
        XCTAssertEqual(updated.configuration?.subtitle, "All read")
    }

    func testPurchaseBadgeUsesContrastingSemanticColorsInBothAppearances() {
        let cell = PurchaseRowCell(style: .default, reuseIdentifier: "purchase")
        cell.setRefundArmed(true)
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            XCTAssertNotEqual(
                cell.pillLabel.textColor.resolvedColor(with: traits),
                cell.pillLabel.backgroundColor?.resolvedColor(with: traits)
            )
        }
    }

    func testRefundMessageInsetsWrapAndGrow() {
        let label = PurchaseMessageLabel()
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.text = "Refund armed for #42 A long movie title\nSwipe left and tap Refund"
        let bounds = CGRect(x: 0, y: 0, width: 288, height: CGFloat.greatestFiniteMagnitude)
        let padded = label.textRect(forBounds: bounds, limitedToNumberOfLines: 0)
        let plain = UILabel()
        plain.numberOfLines = 0
        plain.font = label.font
        plain.text = label.text
        let unpadded = plain.textRect(
            forBounds: bounds.insetBy(dx: 14, dy: 14), limitedToNumberOfLines: 0
        )
        XCTAssertEqual(padded.height, unpadded.height + 28, accuracy: 1)
    }

    func testRenderedLightAndDarkLayouts() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
            window.overrideUserInterfaceStyle = style
            defer { window.isHidden = true }
            let list = NewsEventsListViewController(filter: nil, showsMarkAll: true)
            list.render(state(unread: true))
            let navigation = UINavigationController(rootViewController: list)
            window.rootViewController = navigation
            window.isHidden = false
            window.layoutIfNeeded()
            navigation.view.layoutIfNeeded()
            XCTAssertEqual(list.traitCollection.userInterfaceStyle, style)
            attach(navigation.view, name: "News events \(style.rawValue)")

            let canvas = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 330))
            let root = UIViewController()
            root.view = canvas
            window.frame = canvas.frame
            window.rootViewController = root
            canvas.backgroundColor = .systemGroupedBackground
            let cell = PurchaseRowCell(style: .default, reuseIdentifier: nil)
            canvas.addSubview(cell)
            cell.titleText.text = "A long movie title for a screening"
            cell.subtitleLabel.text = "2026-12-10 19:30"
            cell.refundLabel.text = "Swipe left to refund"
            cell.pillLabel.text = "REFUND"
            cell.setRefundArmed(true)
            cell.frame = CGRect(x: 12, y: 12, width: 296, height: 150)
            let message = PurchaseMessageLabel()
            message.numberOfLines = 0
            message.font = .preferredFont(forTextStyle: .subheadline)
            message.backgroundColor = .label
            message.textColor = .systemBackground
            message.text = "Refund armed for #42 A long movie title\nSwipe left and tap Refund"
            message.layer.cornerRadius = 14
            message.clipsToBounds = true
            canvas.addSubview(message)
            let size = message.sizeThatFits(CGSize(width: 288, height: CGFloat.greatestFiniteMagnitude))
            message.frame = CGRect(x: 16, y: 190, width: 288, height: size.height)
            window.layoutIfNeeded()
            canvas.layoutIfNeeded()
            XCTAssertEqual(cell.traitCollection.userInterfaceStyle, style)
            XCTAssertFalse(cell.contentView.hasAmbiguousLayout)
            attach(canvas, name: "Armed purchase and refund message \(style.rawValue)")
        }
    }

    private func attach(_ view: UIView, name: String) {
        let image = UIGraphicsImageRenderer(bounds: view.bounds).image { context in
            view.layer.render(in: context.cgContext)
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func state(unread: Bool) -> NewsEventsViewModel.State {
        let summary = NewsEventSummary(
            eventId: 42, readStatus: unread ? .unread : .read, eventType: .created,
            eventCreatedAt: "2026-12-09T12:00:00Z", movie: "A long movie title for a screening",
            venue: "Cinema", screeningId: "5", screeningDatesId: "6", date: "2026-12-10 19:30:00"
        )
        return NewsEventsViewModel.State(
            items: [.init(summary: summary, readStatus: summary.readStatus)],
            summaryStatus: .loaded, detailsStatus: .complete
        )
    }

    private func descendants(_ view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }
}
