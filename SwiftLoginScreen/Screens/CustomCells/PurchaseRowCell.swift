// PurchaseRowCell.swift
// Created by Gyorgy Gaspar on 2026.05.23.

//
//  PurchaseCell.swift
//  SwiftCinemas
//
//  Created by GYORGY GASPAR on 2026. 05. 22..
//  Copyright © 2026 George Gaspar. All rights reserved.
//
import UIKit

final class PurchaseRowCell: UITableViewCell {
    // MARK: Lifecycle

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = true
        clipsToBounds = false
        contentView.clipsToBounds = false

        buildHierarchy()
        configureStacks()
        buildConstraints()
        setRefundArmed(false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let movieImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.layer.cornerRadius = 6
        imageView.clipsToBounds = true
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = .clear
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()

    let titleText: UILabel = {
        let label = UILabel()
        label.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .monospacedSystemFont(ofSize: 14, weight: .semibold)
        )
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.textAlignment = .left
        label.isUserInteractionEnabled = false
        label.numberOfLines = 0
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    let subtitleLabel: UILabel = {
        let subtitleLabel = UILabel()
        subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        return subtitleLabel
    }()

    let refundLabel: UILabel = {
        let refundLabel = UILabel()
        refundLabel.font = .preferredFont(forTextStyle: .caption1)
        refundLabel.adjustsFontForContentSizeCategory = true
        refundLabel.numberOfLines = 0
        return refundLabel
    }()

    let pillLabel: UILabel = {
        let pillLabel = UILabel()
        pillLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .monospacedSystemFont(ofSize: 11, weight: .semibold)
        )
        pillLabel.adjustsFontForContentSizeCategory = true
        pillLabel.textAlignment = .center
        pillLabel.layer.cornerRadius = 8
        pillLabel.layer.borderWidth = 1

        pillLabel.clipsToBounds = true
        pillLabel.setContentCompressionResistancePriority(
            .required,
            for: .horizontal
        )
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        return pillLabel
    }()

    func configureCell(with image: UIImage?, title: String) {
        movieImageView.image = image
        titleText.text = title
    }

    /// Arming is distinct from ordinary table selection and never initiates a refund.
    func setRefundArmed(_ armed: Bool) {
        isRefundArmed = armed
        refundLabel.textColor = armed ? .label : .secondaryLabel
        pillLabel.textColor = armed ? .systemBackground : .secondaryLabel
        pillLabel.backgroundColor = armed ? .label : .tertiarySystemFill
        cardView.backgroundColor =
            armed ? .tertiarySystemGroupedBackground : .secondarySystemGroupedBackground
        cardView.layer.borderWidth = armed ? 2 : 1
        updateBorders()
        if armed {
            accessibilityTraits.insert(.selected)
        } else {
            accessibilityTraits.remove(.selected)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        movieImageView.image = nil
        setRefundArmed(false)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateBorders()
    }

    // MARK: Private

    private var isRefundArmed = false
    private let textStack = UIStackView()
    private let leftStack = UIStackView()

    private let cardView: UIView = {
        let cardView = UIView()
        cardView.layer.cornerRadius = 10
        cardView.layer.borderWidth = 1
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = .secondarySystemGroupedBackground
        return cardView
    }()

    private func updateBorders() {
        cardView.layer.borderColor =
            (isRefundArmed ? UIColor.label : .separator)
                .resolvedColor(with: traitCollection).cgColor
        pillLabel.layer.borderColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    }

    private func buildHierarchy() {
        contentView.addSubview(cardView)

        cardView.addSubview(leftStack)
        cardView.addSubview(pillLabel)

        leftStack.addArrangedSubview(movieImageView)
        leftStack.addArrangedSubview(textStack)

        textStack.addArrangedSubview(titleText)
        textStack.addArrangedSubview(subtitleLabel)
        textStack.addArrangedSubview(refundLabel)
    }

    private func configureStacks() {
        leftStack.axis = .horizontal
        leftStack.alignment = .center
        leftStack.spacing = 10
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.translatesAutoresizingMaskIntoConstraints = false
    }

    private func buildConstraints() {
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),

            leftStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 10),
            leftStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            leftStack.topAnchor.constraint(greaterThanOrEqualTo: cardView.topAnchor, constant: 12),
            leftStack.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -12),

            pillLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -10),
            pillLabel.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            pillLabel.topAnchor.constraint(greaterThanOrEqualTo: cardView.topAnchor, constant: 12),
            pillLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -12),
            pillLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 28),
            pillLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 62),

            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: pillLabel.leadingAnchor, constant: -8),

            movieImageView.widthAnchor.constraint(equalToConstant: 38),
            movieImageView.heightAnchor.constraint(equalToConstant: 54),
        ])
    }
}
