import Foundation

@MainActor
final class SeatSelectionViewModel {
    private let seats: SeatsDataManager
    private let basket: BasketDataManager
    private let dates: DatesDataManager
    private let movies: MoviesDataManager
    private let venues: VenuesDataManager
    // The popover outlives checkout's shared Seats/Dates context reset.
    private let screeningDateId: String?
    private let screeningDateText: String?

    init(
        seats: SeatsDataManager, basket: BasketDataManager, dates: DatesDataManager,
        movies: MoviesDataManager, venues: VenuesDataManager
    ) {
        self.seats = seats
        self.basket = basket
        self.dates = dates
        self.movies = movies
        self.venues = venues
        screeningDateId = dates.selectedScreeningDateId
        screeningDateText = dates.selectedScreeningDateText
    }

    var rowKeys: [String] {
        seats.getRows(seats.allSeats)
    }

    var isBasketEmpty: Bool {
        basket.basketItemsBySeatId.isEmpty
    }

    var selectedSeatsById: [Int: String] {
        guard let id = screeningDateId else { return [:] }
        return basket.basketItemsBySeatId.filter { $0.value.screeningDateId == id }.reduce(into: [Int: String]()) {
            result, element in result[element.key] = element.value.seatNumber
        }
    }

    var displayDate: String {
        let text = screeningDateText ?? ""
        let normalized = text.split(separator: ".").first.map(String.init) ?? text
        let date = normalized.isEmpty ? Date() : Date.formatDate(dateString: normalized)
        return String.formatDate(date: date)
    }

    func seats(forRowTag tag: Int) -> [SeatModel] {
        guard tag >= 0, tag < rowKeys.count else { return [] }
        let row = rowKeys[tag]
        return seats.allSeats.filter { $0.seatRow == row }
    }

    func refreshSeats() async throws {
        try Task.checkCancellation()
        // Never render checkout's partial/multi-screening result or pre-payment availability.
        seats.resetNavigationContext()
        guard let screeningDateId, let id = Int(screeningDateId) else {
            throw AppError.decodingFailed
        }
        _ = try await seats.fetchSeats(screeningDateId: id)
        // Restore only the active date, never the purchased basket or its payload.
        if dates.selectedScreeningDateId == nil || dates.selectedScreeningDateId == screeningDateId {
            dates.selectedScreeningDateId = screeningDateId
            dates.selectedScreeningDateText = screeningDateText
        }
        synchronizeSelection()
    }

    func clear() -> Bool {
        guard let id = screeningDateId else { return false }
        basket.basketItemsBySeatId = basket.basketItemsBySeatId.filter { $0.value.screeningDateId != id }
        basket.updateSeatPayload(for: id)
        resetSeatSelection()
        return true
    }

    func resetSeatSelection() {
        seats.selectedSeatIds = []
        seats.selectedSeatNumbers = []
    }

    /// nil preserves the original early-return path when required booking context is absent.
    func toggle(_ selectedSeat: SeatModel) -> Bool? {
        let seatId = selectedSeat.seatId
        let seatNumber = selectedSeat.seatNumber
        guard !selectedSeat.isReserved else { return false }
        if !selectedSeatsById.keys.contains(seatId) {
            guard
                let id = screeningDateId,
                let movieName = movies.selectedMovie?.name,
                let picture = movies.selectedMovie?.largePicture,
                let venueName = venues.selectedVenue?.name,
                let dateString = screeningDateText?.split(separator: ".").first
            else { return nil }
            let date = Date.formatDate(dateString: String(dateString))
            basket.basketItemsBySeatId[seatId] = BasketItem(
                movieName: movieName, seatId: seatId, seatRow: selectedSeat.seatRow,
                seatNumber: seatNumber, price: selectedSeat.price, tax: selectedSeat.tax,
                screeningDateId: id, moviePicture: URLManager.image(picture), venuePicture: "",
                venueName: venueName, screeningDateText: String.formatDate(date: date)
            )
            synchronizeSelection()
            basket.updateSeatPayload(for: id)
            NSLog("SeatId is: \(seatNumber)")
            return true
        } else {
            deselect(seatId: seatId)
            NSLog("SeatId is: \(seatNumber) is already added!")
            return false
        }
    }

    func deselect(seatId: Int) {
        guard let id = screeningDateId,
              basket.basketItemsBySeatId[seatId]?.screeningDateId == id else { return }
        basket.basketItemsBySeatId.removeValue(forKey: seatId)
        synchronizeSelection()
        basket.updateSeatPayload(for: id)
    }

    private func synchronizeSelection() {
        seats.selectedSeatIds = selectedSeatsById.keys.sorted()
        seats.selectedSeatNumbers = selectedSeatsById.values.sorted()
    }

}
