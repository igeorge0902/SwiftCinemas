// PopOver.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

// import FacebookCore
// import Braintree

nonisolated(unsafe) var tickets = [String: String]()
/**
 Legacy seat selection globals were replaced by manager-owned context.
 */
// Legacy table handle. Refresh is owned by PopOver, not BasketVC deallocation.
nonisolated(unsafe) var tableView_: UITableView?
class PopOver: UIViewController, UITableViewDelegate, UITableViewDataSource,
    UIViewControllerTransitioningDelegate {
    private lazy var viewModel = SeatSelectionViewModel(
        seats: .shared, basket: .shared, dates: .shared, movies: .shared, venues: .shared
    )
    private let seatsTableView = UITableView(frame: .zero)
    private let seatStatusButton = UIButton(type: .system)
    private var isRefreshingSeats = false
    private var seatRefreshTask: Task<Void, Never>?

    // MARK: Lifecycle

    // lazy var braintreeClient = BTAPIClient(authorization: "sandbox_dpdzm97y_j3ndqpzrhy4gp2p7")!

    deinit {
        print(#function, "\(self)")
    }

    // MARK: Internal

    lazy var storedOffsets = [Int: CGFloat]()
    lazy var label = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        label.textColor = .label
        label.textAlignment = NSTextAlignment.left
        label.font = .systemFont(ofSize: 13, weight: .semibold)

        view.addSubview(label)
        seatsTableView.delegate = self
        seatsTableView.dataSource = self
        seatsTableView.rowHeight = 75
        seatsTableView.allowsSelection = false
        seatsTableView.accessibilityIdentifier = "seats.rows"
        tableView_ = seatsTableView
        seatStatusButton.titleLabel?.numberOfLines = 0
        seatStatusButton.titleLabel?.textAlignment = .center
        seatStatusButton.accessibilityIdentifier = "seats.refreshStatus"
        seatStatusButton.addTarget(
            self, action: #selector(refreshSeatAvailability), for: .touchUpInside
        )

        let btnNav = UIButton(type: .system)
        applyTopNavigationButtonStyle(btnNav, title: "Clear")
        btnNav.showsTouchWhenHighlighted = true
        btnNav.addTarget(
            self, action: #selector(PopOver.clearSeatsToBeReserved), for: UIControl.Event.touchUpInside
        )

        let btnData = UIButton(type: .system)
        applyTopNavigationButtonStyle(btnData, title: "Basket")
        btnData.showsTouchWhenHighlighted = true
        btnData.addTarget(
            self, action: #selector(PopOver.openBasket), for: UIControl.Event.touchUpInside
        )

        view.addSubview(btnNav)
        view.addSubview(btnData)

        seatsTableView.register(TableViewCell.self, forCellReuseIdentifier: "TableViewCell")
        view.addSubview(seatsTableView)
        for subview in [label, btnNav, btnData, seatsTableView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
        }
        let safeArea = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            btnNav.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 12),
            btnNav.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 16),
            btnNav.heightAnchor.constraint(equalToConstant: 34),
            btnData.topAnchor.constraint(equalTo: btnNav.topAnchor),
            btnData.leadingAnchor.constraint(equalTo: btnNav.trailingAnchor, constant: 10),
            btnData.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -16),
            btnData.widthAnchor.constraint(equalTo: btnNav.widthAnchor),
            btnData.heightAnchor.constraint(equalTo: btnNav.heightAnchor),
            label.topAnchor.constraint(equalTo: btnNav.bottomAnchor, constant: 9),
            label.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -16),
            label.heightAnchor.constraint(equalToConstant: 20),
            seatsTableView.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 15),
            seatsTableView.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
            seatsTableView.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
            seatsTableView.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -30),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        label.text = viewModel.displayDate
        seatsTableView.reloadData()
    }

    override func viewDidAppear(_: Bool) {
        super.viewDidAppear(true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        if isBeingDismissed {
            seatRefreshTask?.cancel()
        }
        if isMovingFromParent {
            viewModel.resetSeatSelection()
        }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

    func numberOfSections(in _: UITableView) -> Int {
        1
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        rowKeys.count
    }

    func tableView(_: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard let tableViewCell = cell as? TableViewCell else { return }

        tableViewCell.setCollectionViewDataSourceDelegate(
            dataSourceDelegate: self, forRow: indexPath.row
        )
        tableViewCell.collectionViewOffset = storedOffsets[indexPath.row] ?? 0
    }

    func tableView(
        _: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt indexPath: IndexPath
    ) {
        guard let tableViewCell = cell as? TableViewCell else { return }

        storedOffsets[indexPath.row] = tableViewCell.collectionViewOffset
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell: TableViewCell =
            tableView.dequeueReusableCell(withIdentifier: "TableViewCell", for: indexPath)
                as! TableViewCell

        cell.backgroundColor = UIColor.groupTableViewBackground
        //  self.cellDelegate = self
        return cell
    }

    @objc func clearSeatsToBeReserved() {
        guard !isRefreshingSeats else { return }
        guard viewModel.clear() else { return }
        seatsTableView.reloadData()
    }

    @objc func openBasket() {
        guard !isRefreshingSeats else { return }
        if viewModel.isBasketEmpty {
            presentAlert(withTitle: "Warning!", message: "No free seat(s) to be reserved!")

        } else {
            let storyboard = UIStoryboard(name: "Storyboard", bundle: nil)
            guard let pvc = storyboard.instantiateViewController(withIdentifier: "Basket") as? BasketVC
            else { return }
            // A custom presentation need not trigger viewWillAppear on its presenter.
            pvc.onDismiss = { [weak self] in
                self?.refreshSeatAvailability()
            }

            pvc.modalPresentationStyle = UIModalPresentationStyle.custom
            pvc.transitioningDelegate = self
            // pvc.view.backgroundColor = UIColor.groupTableViewBackgroundColor()

            present(pvc, animated: true, completion: nil)
        }
    }

    @objc private func refreshSeatAvailability() {
        guard !isRefreshingSeats else { return }
        isRefreshingSeats = true
        seatStatusButton.isEnabled = false
        seatStatusButton.setTitle("Refreshing seats…", for: .normal)
        seatsTableView.backgroundView = seatStatusButton
        seatsTableView.reloadData()

        seatRefreshTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                isRefreshingSeats = false
                seatRefreshTask = nil
                seatsTableView.reloadData()
            }
            do {
                try await viewModel.refreshSeats()
                label.text = viewModel.displayDate
                seatStatusButton.setTitle("No seats available for this screening.", for: .normal)
                seatsTableView.backgroundView = viewModel.rowKeys.isEmpty ? seatStatusButton : nil
            } catch {
                guard !Task.isCancelled else { return }
                NSLog("PopOver refresh seats: %@", error.localizedDescription)
                seatStatusButton.setTitle(
                    "Could not refresh seats.\n\(error.userMessage)\nTap to retry.", for: .normal
                )
                seatStatusButton.isEnabled = true
            }
        }
    }
}

private extension PopOver {
    var rowKeys: [String] {
        isRefreshingSeats ? [] : viewModel.rowKeys
    }

    func seats(forRowTag tag: Int) -> [SeatModel] {
        viewModel.seats(forRowTag: tag)
    }

    var selectedSeatsById: [Int: String] {
        viewModel.selectedSeatsById
    }

    /// The basket is authoritative, including after reload, reuse and rejected selections.
    func synchronizeSelection(
        in collectionView: UICollectionView, at indexPath: IndexPath,
        cell: UICollectionViewCell? = nil
    ) {
        let seatsForRow = seats(forRowTag: collectionView.tag)
        guard seatsForRow.indices.contains(indexPath.item) else { return }
        let selected = selectedSeatsById[seatsForRow[indexPath.item].seatId] != nil
        if selected {
            collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
        } else {
            collectionView.deselectItem(at: indexPath, animated: false)
        }
        let visibleCell = cell ?? collectionView.cellForItem(at: indexPath)
        visibleCell?.isSelected = selected
        visibleCell?.layer.borderWidth = selected ? 4 : 1
        if selected {
            visibleCell?.accessibilityTraits.insert(.selected)
        } else {
            visibleCell?.accessibilityTraits.remove(.selected)
        }
    }
}

extension PopOver: UICollectionViewDelegate, UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection _: Int) -> Int {
        seats(forRowTag: collectionView.tag).count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath)
        -> UICollectionViewCell {
        let cell: SeatCells =
            collectionView.dequeueReusableCell(withReuseIdentifier: "SeatCells", for: indexPath)
                as! SeatCells
        // cell.cellDelegate = self

        let seatsForRow = seats(forRowTag: collectionView.tag)
        guard indexPath.item < seatsForRow.count else { return cell }
        let seat = seatsForRow[indexPath.item]
        let total = Double(seat.price) * seat.tax
        let myTextAttribute: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(
                ofSize: 13, weight: .semibold
            ),
        ]
        let detailText = NSMutableAttributedString(
            string: seat.seatNumber,
            attributes: myTextAttribute
        )
        let myTextAttribute_: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(
                ofSize: 11, weight: .semibold
            ),
        ]
        let priceTag = NSMutableAttributedString(
            string: String(total).appending(" Ft"),
            attributes: myTextAttribute_
        )

        cell.textLabel.attributedText = detailText
        cell.priceLabel.attributedText = priceTag
        cell.layer.borderColor = UIColor.gray.cgColor
        cell.layer.borderWidth = 1
        cell.layer.cornerRadius = 5
        cell.backgroundColor = seat.isReserved ? UIColor.darkGray : UIColor.lightGray
        cell.isAccessibilityElement = true
        cell.accessibilityIdentifier = "seats.seat.\(seat.seatId)"
        cell.accessibilityLabel = "\(seat.seatNumber), \(priceTag.string)"
        cell.accessibilityTraits = seat.isReserved ? [.button, .notEnabled] : [.button]
        synchronizeSelection(in: collectionView, at: indexPath, cell: cell)

        return cell
    }

    func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt indexPath: IndexPath)
        -> Bool {
        let seatsForRow = seats(forRowTag: collectionView.tag)
        return seatsForRow.indices.contains(indexPath.item) && !seatsForRow[indexPath.item].isReserved
    }

    func collectionView(
        _ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        synchronizeSelection(in: collectionView, at: indexPath, cell: cell)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let seatsForRow = seats(forRowTag: collectionView.tag)
        guard seatsForRow.indices.contains(indexPath.item) else { return }
        let selectedSeat = seatsForRow[indexPath.item]
        if !selectedSeat.isReserved {
            _ = viewModel.toggle(selectedSeat)
        }
        synchronizeSelection(in: collectionView, at: indexPath)
    }

    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        let seatsForRow = seats(forRowTag: collectionView.tag)
        guard seatsForRow.indices.contains(indexPath.item) else { return }
        let seatId = seatsForRow[indexPath.item].seatId
        viewModel.deselect(seatId: seatId)
        synchronizeSelection(in: collectionView, at: indexPath)
    }

    /// do something when user touches cell
    func collectionView(_ collectionView: UICollectionView, didHighlightItemAt indexPath: IndexPath) {
        synchronizeSelection(in: collectionView, at: indexPath)
    }

    /// do something when user releases touch
    func collectionView(_ collectionView: UICollectionView, didUnhighlightItemAt indexPath: IndexPath) {
        synchronizeSelection(in: collectionView, at: indexPath)
    }
}
