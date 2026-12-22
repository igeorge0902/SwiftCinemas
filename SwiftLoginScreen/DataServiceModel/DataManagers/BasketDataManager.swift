// BasketDataManager.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import Foundation
import UIKit

/// Manages shopping basket, payments, and purchases
@MainActor
final class BasketDataManager: SharedDataManager, HasAppServices {
    // MARK: Lifecycle

    private init() {}

    // MARK: Internal

    static let shared = BasketDataManager()

    static var domain: String {
        "Basket"
    }

    var appServices: AppServices!

    // MARK: - Navigation Context

    /// Order ID for the in-progress payment (set before navigating to checkout)
    var currentOrderId: String?

    /// Seats-to-reserve string passed to fullcheckout2 (e.g. "A1-B2-")
    var currentSeatsToBeReserved: String?

    /// Basket items keyed by seatId (replaces global `BasketData_`)
    var basketItemsBySeatId: [Int: BasketItem] = [:]

    /// Seats-to-reserve payload keyed by screeningDateId (replaces global `Seats`)
    var seatsToReservePayloadByScreening: [String: String] = [:]

    /// Reset context after payment completes or is cancelled
    func resetNavigationContext() {
        currentOrderId = nil
        currentSeatsToBeReserved = nil
        basketItemsBySeatId = [:]
        seatsToReservePayloadByScreening = [:]
    }

    func updateSeatPayload(for screeningDateId: String) {
        let seatNumbers = basketItemsBySeatId.values
            .filter { $0.screeningDateId == screeningDateId }
            .map(\.seatNumber)
            .sorted()
        if seatNumbers.isEmpty {
            seatsToReservePayloadByScreening.removeValue(forKey: screeningDateId)
        } else {
            seatsToReservePayloadByScreening[screeningDateId] = seatNumbers.map { "\($0)-" }.joined()
        }
    }

    /// Build `seatsToBeReserved` JSON payload expected by checkout endpoint.
    func makeSeatsToBeReservedPayload() throws -> String {
        let seatData = seatsToReservePayloadByScreening.map { key, value in
            ["screeningDateId": key, "seat": value] as NSDictionary
        }
        let payload: NSDictionary = ["seatsToBeReserved": seatData]
        let serialized = try JSONSerialization.data(withJSONObject: payload, options: [])
        guard let jsonString = String(data: serialized, encoding: .utf8) else {
            throw AppError.decodingFailed
        }
        return jsonString
    }

    // MARK: Private

    private var loginGateway: LoginGatewayService {
        appServices.loginGateway
    }
}
