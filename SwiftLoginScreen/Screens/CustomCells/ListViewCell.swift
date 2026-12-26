// ListViewCell.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

class ListViewCell: UITableViewCell {
    // MARK: Lifecycle

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .systemBackground
        contentView.backgroundColor = .systemBackground
        selectionStyle = .none

        layer.cornerRadius = 14
        layer.borderWidth = 1
        layer.borderColor = UIColor.separator.cgColor
        layer.masksToBounds = true

        contentView.addSubview(movieImageView)
        contentView.addSubview(titleText)
        contentView.addSubview(ratingLabel)
        contentView.addSubview(favoriteButton)

        favoriteButton.addTarget(self, action: #selector(didTapFavorite), for: .touchUpInside)

        buildConstraints()
        // Default: full layout
        applyFullLayout()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: MovieCardLayout.browseHeight)
    }

    let movieImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = .clear
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()

    let titleText: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textColor = .label
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        label.numberOfLines = 2
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    let ratingLabel: UILabel = {
        let label = UILabel()
        label.textColor = .secondaryLabel
        label.font = .systemFont(ofSize: 12)
        label.textAlignment = .center
        label.numberOfLines = 1
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    let favoriteButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.tintColor = .label
        button.setImage(UIImage(systemName: "star"), for: .normal)
        button.setPreferredSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold), forImageIn: .normal
        )
        return button
    }()

    var favoriteTapHandler: (() -> Void)?

    override func prepareForReuse() {
        super.prepareForReuse()
        favoriteTapHandler = nil
    }

    /// Call with `true` for admin/update rows (text-only, 60pt height).
    func configureLayout(compact: Bool) {
        if compact {
            NSLayoutConstraint.deactivate(fullConstraints)
            NSLayoutConstraint.activate(compactConstraints)
            movieImageView.isHidden = true
            ratingLabel.isHidden = true
            favoriteButton.isHidden = true
            titleText.textAlignment = .left
            layer.cornerRadius = 0
            layer.borderWidth = 0
        } else {
            NSLayoutConstraint.deactivate(compactConstraints)
            NSLayoutConstraint.activate(fullConstraints)
            movieImageView.isHidden = false
            ratingLabel.isHidden = false
            favoriteButton.isHidden = false
            titleText.textAlignment = .center
            layer.cornerRadius = 14
            layer.borderWidth = 1
            layer.borderColor = UIColor.separator.cgColor
        }
        setNeedsLayout()
    }

    func configureCell(with image: UIImage?, title: String) {
        movieImageView.image = image
        titleText.text = title
    }

    func configureCellDesign(
        title: NSAttributedString, rating: NSAttributedString, isFavorite: Bool,
        onFavoriteTap: (() -> Void)?
    ) {
        titleText.attributedText = title
        ratingLabel.attributedText = rating
        favoriteTapHandler = onFavoriteTap
        favoriteButton.setImage(UIImage(systemName: isFavorite ? "star.fill" : "star"), for: .normal)
        favoriteButton.accessibilityLabel = isFavorite ? "Remove from favorites" : "Add to favorites"
        
        movieImageView.contentMode = .scaleAspectFill
        movieImageView.clipsToBounds = true
        titleText.font = .preferredFont(forTextStyle: .headline)
        titleText.adjustsFontForContentSizeCategory = true
        titleText.textAlignment = .left
        ratingLabel.font = .preferredFont(forTextStyle: .caption1)
        ratingLabel.adjustsFontForContentSizeCategory = true
        ratingLabel.textColor = CinemaStyle.secondaryText
        ratingLabel.textAlignment = .left
        favoriteButton.tintColor = CinemaStyle.text
    }

    // MARK: Private

    // Constraints that differ between compact (text-only) and full (image+text) layouts
    private var compactConstraints: [NSLayoutConstraint] = []
    private var fullConstraints: [NSLayoutConstraint] = []
    private var sharedConstraints: [NSLayoutConstraint] = []

    private func buildConstraints() {
        // ── Shared: image width/position ──
        sharedConstraints = [
            movieImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            movieImageView.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.8),
        ]

        movieImageView.layer.cornerRadius = 12
        movieImageView.layer.masksToBounds = true
        movieImageView.backgroundColor = .secondarySystemBackground

        // ── Full (180pt, image on top, label below) ──
        fullConstraints = [
            contentView.heightAnchor.constraint(equalToConstant: 180),
            movieImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            movieImageView.heightAnchor.constraint(lessThanOrEqualToConstant: 120),
            movieImageView.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
            titleText.topAnchor.constraint(equalTo: movieImageView.bottomAnchor, constant: 8),
            titleText.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            titleText.widthAnchor.constraint(equalTo: movieImageView.widthAnchor),
            ratingLabel.topAnchor.constraint(equalTo: titleText.bottomAnchor, constant: 4),
            ratingLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            ratingLabel.widthAnchor.constraint(equalTo: movieImageView.widthAnchor),
            ratingLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            favoriteButton.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            favoriteButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            favoriteButton.widthAnchor.constraint(equalToConstant: 32),
            favoriteButton.heightAnchor.constraint(equalToConstant: 32),
        ]

        // ── Compact (60pt, label only, image hidden) ──
        compactConstraints = [
            titleText.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            titleText.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            titleText.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ]

        NSLayoutConstraint.activate(sharedConstraints)
    }

    private func applyFullLayout() {
        NSLayoutConstraint.activate(fullConstraints)
    }

    @objc private func didTapFavorite() {
        favoriteTapHandler?()
    }

    private func addShadow() {
        contentView.layer.shadowColor = UIColor.black.cgColor
        contentView.layer.shadowOpacity = 0.3
        contentView.layer.shadowOffset = CGSize(width: 0, height: 2)
        contentView.layer.shadowRadius = 4
        contentView.layer.masksToBounds = false
    }
}
