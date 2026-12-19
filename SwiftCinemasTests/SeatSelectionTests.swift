@testable import SwiftCinemas
import UIKit
import XCTest

@MainActor
final class SeatSelectionTests: XCTestCase {
    func testRepeatedTapsKeepBasketUIKitAndHighlightAppearanceInSync() throws {
        try withSeatContext {
            let controller = makePopover()
            let collection = try collection(in: controller)
            let index = IndexPath(item: 0, section: 0)
            for tap in 1 ... 8 {
                simulateTap(in: collection, controller: controller, at: index)
                let selected = tap % 2 == 1
                try assertSelection(selected, in: collection, at: index)
                XCTAssertEqual(BasketDataManager.shared.basketItemsBySeatId.count, selected ? 1 : 0)
                XCTAssertEqual(BasketDataManager.shared.seatsToReservePayloadByScreening["7"], selected ? "A1-" : nil)
                XCTAssertEqual(SeatsDataManager.shared.selectedSeatIds, selected ? [1] : [])
            }
        }
    }

    func testReopeningAndRowReuseRestoreRealUIKitSelection() throws {
        try withSeatContext {
            let original = makePopover()
            let index = IndexPath(item: 0, section: 0)
            try simulateTap(in: collection(in: original), controller: original, at: index)

            let reopened = makePopover()
            let collection = try collection(in: reopened)
            try assertSelection(true, in: collection, at: index)
            simulateTap(in: collection, controller: reopened, at: index)
            try assertSelection(false, in: collection, at: index)
            simulateTap(in: collection, controller: reopened, at: index)
            try assertSelection(true, in: collection, at: index)

            // Rebind the same row cell/collection to a different row, then back.
            let row = try XCTUnwrap(collection.superview?.superview as? TableViewCell)
            row.setCollectionViewDataSourceDelegate(dataSourceDelegate: reopened, forRow: 1)
            collection.layoutIfNeeded()
            try assertSelection(false, in: collection, at: index)
            XCTAssertEqual(BasketDataManager.shared.basketItemsBySeatId.count, 1)
            row.setCollectionViewDataSourceDelegate(dataSourceDelegate: reopened, forRow: 0)
            collection.layoutIfNeeded()
            try assertSelection(true, in: collection, at: index)
            simulateTap(in: collection, controller: reopened, at: index)
            try assertSelection(false, in: collection, at: index)
        }
    }

    func testReservedSeatsCannotBeSelectedAndReuseClearsSelectedAppearance() throws {
        try withSeatContext {
            let controller = makePopover()
            let collection = try collection(in: controller)
            let reserved = IndexPath(item: 1, section: 0)
            XCTAssertFalse(controller.collectionView(collection, shouldSelectItemAt: reserved))
            simulateTap(in: collection, controller: controller, at: reserved)
            try assertSelection(false, in: collection, at: reserved)
            let cell = try XCTUnwrap(collection.cellForItem(at: reserved))
            XCTAssertEqual(cell.backgroundColor, .darkGray)
            XCTAssertTrue(cell.accessibilityTraits.contains(.notEnabled))
            XCTAssertTrue(BasketDataManager.shared.basketItemsBySeatId.isEmpty)

            let available = IndexPath(item: 0, section: 0)
            simulateTap(in: collection, controller: controller, at: available)
            let reused = try XCTUnwrap(collection.cellForItem(at: available))
            controller.collectionView(collection, willDisplay: reused, forItemAt: reserved)
            XCTAssertFalse(reused.isSelected)
            XCTAssertEqual(reused.layer.borderWidth, 1)
            XCTAssertFalse(reused.accessibilityTraits.contains(.selected))
        }
    }

    func testMissingBookingContextRollsBackUIKitSelection() throws {
        try withSeatContext {
            MoviesDataManager.shared.selectedMovie = nil
            let controller = makePopover()
            let collection = try collection(in: controller)
            let index = IndexPath(item: 0, section: 0)
            simulateTap(in: collection, controller: controller, at: index)
            try assertSelection(false, in: collection, at: index)
            XCTAssertTrue(BasketDataManager.shared.basketItemsBySeatId.isEmpty)
            XCTAssertTrue(BasketDataManager.shared.seatsToReservePayloadByScreening.isEmpty)
        }
    }

    func testClearAndReappearanceDoNotRetainSelectionOrDuplicateTables() throws {
        try withSeatContext {
            let controller = makePopover()
            let index = IndexPath(item: 0, section: 0)
            try simulateTap(in: collection(in: controller), controller: controller, at: index)
            controller.clearSeatsToBeReserved()
            try assertSelection(false, in: collection(in: controller), at: index)
            controller.viewWillAppear(false)
            controller.view.layoutIfNeeded()
            try assertSelection(false, in: collection(in: controller), at: index)
            XCTAssertEqual(controller.view.subviews.filter { $0 is UITableView }.count, 1)
            XCTAssertTrue(BasketDataManager.shared.basketItemsBySeatId.isEmpty)
        }
    }

    func testResizedPopoverKeepsLastRowReachableAndHorizontalRowsScrollable() throws {
        try withSeatContext {
            let controller = makePopover()
            let table = try table(in: controller)
            let originalHeight = table.bounds.height
            controller.view.frame.size = CGSize(width: 280, height: 300)
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
            XCTAssertLessThan(table.bounds.height, originalHeight)
            XCTAssertTrue(controller.view.bounds.contains(table.frame))
            XCTAssertEqual(table.frame.maxY, controller.view.safeAreaLayoutGuide.layoutFrame.maxY - 30, accuracy: 1)
            XCTAssertGreaterThan(table.contentSize.height, table.bounds.height)
            let last = IndexPath(row: 17, section: 0)
            table.scrollToRow(at: last, at: .bottom, animated: false)
            table.layoutIfNeeded()
            XCTAssertGreaterThan(table.contentOffset.y, 0)
            XCTAssertTrue(table.indexPathsForVisibleRows?.contains(last) == true)
            let row = try XCTUnwrap(table.cellForRow(at: last) as? TableViewCell)
            let collection = try XCTUnwrap(row.collectionView)
            collection.layoutIfNeeded()
            XCTAssertEqual(collection.bounds.size, row.contentView.bounds.size)
            XCTAssertGreaterThan(collection.contentSize.width, collection.bounds.width)
            let point = collection.convert(CGPoint(x: 30, y: 30), to: controller.view)
            let hit = try XCTUnwrap(controller.view.hitTest(point, with: nil))
            XCTAssertTrue(hit.isDescendant(of: collection))
            collection.scrollToItem(at: IndexPath(item: 11, section: 0), at: .right, animated: false)
            XCTAssertGreaterThan(collection.contentOffset.x, 0)
        }
    }

    private func simulateTap(in collection: UICollectionView, controller: PopOver, at index: IndexPath) {
        controller.collectionView(collection, didHighlightItemAt: index)
        if collection.indexPathsForSelectedItems?.contains(index) == true {
            collection.deselectItem(at: index, animated: false)
            controller.collectionView(collection, didDeselectItemAt: index)
        } else if controller.collectionView(collection, shouldSelectItemAt: index) {
            collection.selectItem(at: index, animated: false, scrollPosition: [])
            controller.collectionView(collection, didSelectItemAt: index)
        }
        controller.collectionView(collection, didUnhighlightItemAt: index)
    }

    private func assertSelection(_ selected: Bool, in collection: UICollectionView, at index: IndexPath,
                                 file: StaticString = #filePath, line: UInt = #line) throws
    {
        let cell = try XCTUnwrap(collection.cellForItem(at: index), file: file, line: line)
        XCTAssertEqual(collection.indexPathsForSelectedItems?.contains(index) == true, selected, file: file, line: line)
        XCTAssertEqual(cell.isSelected, selected, file: file, line: line)
        XCTAssertEqual(cell.layer.borderWidth, selected ? 4 : 1, file: file, line: line)
        XCTAssertEqual(cell.accessibilityTraits.contains(.selected), selected, file: file, line: line)
    }

    private func makePopover() -> PopOver {
        let controller = PopOver()
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
        controller.viewWillAppear(false)
        controller.view.layoutIfNeeded()
        return controller
    }

    private func table(in controller: PopOver) throws -> UITableView {
        try XCTUnwrap(controller.view.subviews.compactMap { $0 as? UITableView }.first)
    }

    private func collection(in controller: PopOver) throws -> UICollectionView {
        let table = try table(in: controller)
        table.layoutIfNeeded()
        let row = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)) as? TableViewCell)
        row.layoutIfNeeded()
        row.collectionView.layoutIfNeeded()
        return row.collectionView
    }

    /// Shared managers have private initializers; isolate and restore every touched value.
    private func withSeatContext(_ body: () throws -> Void) rethrows {
        let seats = SeatsDataManager.shared
        let basket = BasketDataManager.shared
        let dates = DatesDataManager.shared
        let movies = MoviesDataManager.shared
        let venues = VenuesDataManager.shared
        let oldSeats = seats.allSeats
        let oldIDs = seats.selectedSeatIds
        let oldNumbers = seats.selectedSeatNumbers
        let oldItems = basket.basketItemsBySeatId
        let oldPayload = basket.seatsToReservePayloadByScreening
        let oldDateID = dates.selectedScreeningDateId
        let oldDateText = dates.selectedScreeningDateText
        let oldMovie = movies.selectedMovie
        let oldVenue = venues.selectedVenue
        let oldTable = tableView_
        defer {
            seats.allSeats = oldSeats
            seats.selectedSeatIds = oldIDs
            seats.selectedSeatNumbers = oldNumbers
            basket.basketItemsBySeatId = oldItems
            basket.seatsToReservePayloadByScreening = oldPayload
            dates.selectedScreeningDateId = oldDateID
            dates.selectedScreeningDateText = oldDateText
            movies.selectedMovie = oldMovie
            venues.selectedVenue = oldVenue
            tableView_ = oldTable
        }
        seats.allSeats = (0 ..< 18).flatMap { row in
            (0 ..< 12).map { column in
                let letter = String(UnicodeScalar(65 + row)!)
                return SeatModel(seatId: row * 12 + column + 1, seatNumber: "\(letter)\(column + 1)",
                                 seatRow: letter, isReserved: row == 0 && column == 1, price: 1000, tax: 1.27)
            }
        }
        seats.selectedSeatIds = []
        seats.selectedSeatNumbers = []
        basket.basketItemsBySeatId = [:]
        basket.seatsToReservePayloadByScreening = [:]
        dates.selectedScreeningDateId = "7"
        dates.selectedScreeningDateText = "2026-12-11 19:30:00"
        movies.selectedMovie = Movie(movieId: 1, movieIdString: "1", name: "Test", detail: "",
                                     largePicture: "", imdbUrl: "")
        venues.selectedVenue = Venue(venuesId: 1, name: "Test", address: "", venuesPicture: "",
                                     screenId: "1", locationId: 1)
        try body()
    }
}
