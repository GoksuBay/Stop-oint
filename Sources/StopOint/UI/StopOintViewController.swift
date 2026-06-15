//
//  StopOintViewController.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

public final class StopOintViewController: UIViewController {
    private struct Section: Hashable {
        let id: String
        let displayName: String
    }

    private let service: StopOintServiceProtocol
    private var allSections: [Section] = []
    private var allItemsBySection: [String: [StopOintItem]] = [:]
    private var searchQuery = ""

    private lazy var searchController: UISearchController = {
        let controller = UISearchController(searchResultsController: nil)
        controller.obscuresBackgroundDuringPresentation = false
        controller.hidesNavigationBarDuringPresentation = false
        controller.searchResultsUpdater = self
        controller.searchBar.placeholder = "Search endpoints..."
        controller.searchBar.autocapitalizationType = .none
        controller.searchBar.autocorrectionType = .no
        return controller
    }()

    private lazy var collectionView: UICollectionView = {
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        collectionView.backgroundColor = StopOintMetrics.backgroundColor
        collectionView.keyboardDismissMode = .onDrag
        return collectionView
    }()

    private lazy var emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "No endpoints found"
        label.font = .systemFont(ofSize: 16, weight: .regular)
        label.textColor = StopOintMetrics.secondaryTextColor
        label.textAlignment = .center
        label.numberOfLines = 0
        label.isHidden = true
        return label
    }()

    private lazy var dataSource = makeDataSource()

    public init(service: StopOintServiceProtocol = StopOintService.shared) {
        self.service = service
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupNavigationBar()
        setupView()
        reloadData()
    }

    private func setupNavigationBar() {
        title = "Stop-oint"

        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Reset",
            style: .plain,
            target: self,
            action: #selector(resetAllTapped)
        )

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(closeTapped)
        )
    }

    private func setupView() {
        definesPresentationContext = true
        view.backgroundColor = StopOintMetrics.backgroundColor
        view.addSubview(collectionView)
        view.addSubview(emptyStateLabel)

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyStateLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: StopOintMetrics.padding),
            emptyStateLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -StopOintMetrics.padding),
        ])

        collectionView.registerStopOintCell(StopOintEndpointCell.self)
        collectionView.registerStopOintHeader(StopOintSectionHeaderView.self)
    }

    private func makeLayout() -> UICollectionViewCompositionalLayout {
        UICollectionViewCompositionalLayout { _, _ in
            let itemSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .estimated(64)
            )
            let item = NSCollectionLayoutItem(layoutSize: itemSize)

            let groupSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .estimated(64)
            )
            let group = NSCollectionLayoutGroup.vertical(layoutSize: groupSize, subitems: [item])

            let section = NSCollectionLayoutSection(group: group)
            section.interGroupSpacing = StopOintMetrics.spacingSmall
            section.contentInsets = NSDirectionalEdgeInsets(
                top: StopOintMetrics.spacingMedium,
                leading: StopOintMetrics.padding,
                bottom: StopOintMetrics.padding,
                trailing: StopOintMetrics.padding
            )

            let headerSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .absolute(52)
            )
            let header = NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: headerSize,
                elementKind: UICollectionView.elementKindSectionHeader,
                alignment: .top
            )
            section.boundarySupplementaryItems = [header]

            return section
        }
    }

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, StopOintItem> {
        let dataSource = UICollectionViewDiffableDataSource<Section, StopOintItem>(collectionView: collectionView) { collectionView, indexPath, item in
            let cell: StopOintEndpointCell = collectionView.dequeueStopOintCell(for: indexPath)
            cell.configure(with: item)
            cell.onToggleChanged = { [weak self] isEnabled in
                self?.updateEndpoint(id: item.id, isEnabled: isEnabled)
            }
            return cell
        }

        dataSource.supplementaryViewProvider = { [weak dataSource] collectionView, kind, indexPath in
            guard kind == UICollectionView.elementKindSectionHeader,
                  let dataSource,
                  indexPath.section < dataSource.snapshot().sectionIdentifiers.count
            else {
                return UICollectionReusableView()
            }

            let section = dataSource.snapshot().sectionIdentifiers[indexPath.section]
            let header: StopOintSectionHeaderView = collectionView.dequeueStopOintSupplementaryView(
                ofKind: kind,
                for: indexPath
            )
            header.configure(title: section.displayName, subtitle: section.id)
            return header
        }

        return dataSource
    }

    private func reloadData() {
        let categories = service.categories()
        allSections = categories.map { Section(id: $0.id, displayName: $0.displayName) }
        allItemsBySection = Dictionary(
            uniqueKeysWithValues: categories.map { ($0.id, $0.endpoints) }
        )

        applyFilteredSnapshot(animated: false)
    }

    private func applyFilteredSnapshot(animated: Bool) {
        let (visibleSections, visibleItemsBySection) = filteredContent()

        var snapshot = NSDiffableDataSourceSnapshot<Section, StopOintItem>()
        snapshot.appendSections(visibleSections)

        for section in visibleSections {
            snapshot.appendItems(visibleItemsBySection[section.id] ?? [], toSection: section)
        }

        dataSource.apply(snapshot, animatingDifferences: animated)

        let isSearching = !normalizedSearchQuery.isEmpty
        let hasResults = visibleSections.contains { !(visibleItemsBySection[$0.id] ?? []).isEmpty }
        emptyStateLabel.isHidden = !isSearching || hasResults
        collectionView.isHidden = isSearching && !hasResults
    }

    private var normalizedSearchQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func filteredContent() -> ([Section], [String: [StopOintItem]]) {
        let query = normalizedSearchQuery
        guard !query.isEmpty else {
            return (allSections, allItemsBySection)
        }

        var visibleSections: [Section] = []
        var visibleItemsBySection: [String: [StopOintItem]] = [:]

        for section in allSections {
            let sectionMatches = section.displayName.lowercased().contains(query)
                || section.id.lowercased().contains(query)

            let matchingItems = (allItemsBySection[section.id] ?? []).filter { item in
                item.caseName.lowercased().contains(query)
                    || item.path.lowercased().contains(query)
                    || item.httpMethod.lowercased().contains(query)
                    || item.id.lowercased().contains(query)
            }

            if sectionMatches {
                visibleSections.append(section)
                visibleItemsBySection[section.id] = allItemsBySection[section.id] ?? []
            } else if !matchingItems.isEmpty {
                visibleSections.append(section)
                visibleItemsBySection[section.id] = matchingItems
            }
        }

        return (visibleSections, visibleItemsBySection)
    }

    private func updateEndpoint(id: String, isEnabled: Bool) {
        service.setEndpointEnabled(id: id, isEnabled: isEnabled)
        reloadData()
    }

    @objc private func resetAllTapped() {
        service.resetAllEndpoints()
        reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

extension StopOintViewController: UISearchResultsUpdating {
    public func updateSearchResults(for searchController: UISearchController) {
        searchQuery = searchController.searchBar.text ?? ""
        applyFilteredSnapshot(animated: true)
    }
}
