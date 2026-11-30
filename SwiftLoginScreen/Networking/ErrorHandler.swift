// ErrorHandler.swift
// Created by Gyorgy Gaspar on 2026.05.23.

enum ErrorHandler {
    static func message(for error: AppError) -> String {
        switch error {
        case .networkFailure:
            "No internet connection"

        case .authRequired:
            "Session expired"

        case .activationRequired:
            "Activation required"

        case let .httpError(_, message):
            message.isEmpty ? "Server error" : message

        case .decodingFailed:
            "Invalid data received"
        }
    }
}
