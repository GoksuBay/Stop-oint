//
//  StopOintSectionHeaderView.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

final class StopOintSectionHeaderView: UICollectionReusableView, StopOintReusableView {
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 16, weight: .semibold)
        label.textColor = StopOintMetrics.primaryTextColor
        return label
    }()

    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12, weight: .regular)
        label.textColor = StopOintMetrics.secondaryTextColor
        return label
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func configure(title: String, subtitle: String) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
    }

    private func setupView() {
        backgroundColor = StopOintMetrics.secondaryBackgroundColor

        let stackView = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stackView.axis = .vertical
        stackView.spacing = 2
        stackView.alignment = .leading
        stackView.isUserInteractionEnabled = false

        addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: StopOintMetrics.padding),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -StopOintMetrics.padding),
            stackView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }
}
