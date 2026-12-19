// AdminUIStyle.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

extension UIButton {
    func applyAdminPrimaryButtonStyle(fontSize: CGFloat = 13, cornerRadius: CGFloat = 14) {
        backgroundColor = .black
        applyAdminActionButtonStyle(fontSize: fontSize, cornerRadius: cornerRadius)
    }

    func applyAdminDestructiveButtonStyle(fontSize: CGFloat = 13, cornerRadius: CGFloat = 14) {
        backgroundColor = .systemRed
        applyAdminActionButtonStyle(fontSize: fontSize, cornerRadius: cornerRadius)
    }

    private func applyAdminActionButtonStyle(fontSize: CGFloat, cornerRadius: CGFloat) {
        setTitleColor(.white, for: .normal)
        setTitleColor(UIColor.white.withAlphaComponent(0.45), for: .disabled)
        tintColor = .white
        titleLabel?.font = .systemFont(ofSize: fontSize, weight: .semibold)
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
    }

    func applyAdminSelectButtonStyle() {
        backgroundColor = .tertiarySystemFill
        setTitleColor(.label, for: .normal)
        setTitleColor(.tertiaryLabel, for: .disabled)
        tintColor = .label
        titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous
        contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
    }
}
