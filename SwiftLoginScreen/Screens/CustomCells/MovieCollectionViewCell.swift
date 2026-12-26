// MovieCollectionViewCell.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

class MovieCollectionViewCell: UICollectionViewCell {
    // MARK: Lifecycle

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    var imageView: UIImageView!
    var textLabel: UILabel!
    var categoryLabel: UILabel!
    var screeningDateLabel: UILabel!
    var chevronLabel: UILabel!
    var representedImagePath: String?

    override func prepareForReuse() {
        super.prepareForReuse()
        representedImagePath = nil
        imageView.image = nil
        textLabel.attributedText = nil
        categoryLabel.attributedText = nil
        screeningDateLabel.attributedText = nil
    }

    func configureCellDesign(
        title: String, category: String, screeningDate: String, fontName: String? = nil,
        fontSize: CGFloat = 14
    ) {
        let titleFont =
            fontName.flatMap { UIFont(name: $0, size: fontSize) }
                ?? .systemFont(ofSize: fontSize, weight: .semibold)
        textLabel.attributedText = NSAttributedString(
            string: title,
            attributes: [
                .font: titleFont,
                .foregroundColor: UIColor.label,
            ]
        )

        let metadataFont = fontName.flatMap { UIFont(name: $0, size: 12) } ?? .systemFont(ofSize: 12)
        categoryLabel.attributedText = NSAttributedString(
            string: category,
            attributes: [
                .font: metadataFont,
                .foregroundColor: UIColor.secondaryLabel,
            ]
        )
        screeningDateLabel.attributedText = NSAttributedString(
            string: screeningDate,
            attributes: [
                .font: metadataFont,
                .foregroundColor: UIColor.secondaryLabel,
            ]
        )
    }

    // MARK: Private

    private func setupViews() {
        contentView.backgroundColor = .systemBackground
        contentView.layer.cornerRadius = 12
        contentView.layer.borderWidth = 1
        contentView.layer.borderColor = UIColor.separator.cgColor
        contentView.layer.masksToBounds = true

        imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.backgroundColor = .secondarySystemBackground
        contentView.addSubview(imageView)

        textLabel = UILabel()
        textLabel.numberOfLines = 1
        textLabel.textColor = .label
        contentView.addSubview(textLabel)

        categoryLabel = UILabel()
        categoryLabel.numberOfLines = 1
        categoryLabel.textColor = .secondaryLabel
        contentView.addSubview(categoryLabel)

        screeningDateLabel = UILabel()
        screeningDateLabel.numberOfLines = 1
        screeningDateLabel.textColor = .secondaryLabel
        contentView.addSubview(screeningDateLabel)

        chevronLabel = UILabel()
        chevronLabel.text = "›"
        chevronLabel.textColor = .tertiaryLabel
        chevronLabel.font = .systemFont(ofSize: 18, weight: .medium)
        contentView.addSubview(chevronLabel)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        textLabel.translatesAutoresizingMaskIntoConstraints = false
        categoryLabel.translatesAutoresizingMaskIntoConstraints = false
        screeningDateLabel.translatesAutoresizingMaskIntoConstraints = false
        chevronLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            imageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 52),
            imageView.heightAnchor.constraint(equalToConstant: 52),

            chevronLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            chevronLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            chevronLabel.widthAnchor.constraint(equalToConstant: 12),

            textLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            textLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 12),
            textLabel.trailingAnchor.constraint(equalTo: chevronLabel.leadingAnchor, constant: -8),

            categoryLabel.topAnchor.constraint(equalTo: textLabel.bottomAnchor, constant: 6),
            categoryLabel.leadingAnchor.constraint(equalTo: textLabel.leadingAnchor),
            categoryLabel.trailingAnchor.constraint(equalTo: textLabel.trailingAnchor),

            screeningDateLabel.topAnchor.constraint(equalTo: categoryLabel.bottomAnchor, constant: 3),
            screeningDateLabel.leadingAnchor.constraint(equalTo: textLabel.leadingAnchor),
            screeningDateLabel.trailingAnchor.constraint(equalTo: textLabel.trailingAnchor),
            screeningDateLabel.bottomAnchor.constraint(
                lessThanOrEqualTo: contentView.bottomAnchor, constant: -12
            ),
        ])
    }
}
