//
//  StopOintEndpointCell.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

final class StopOintEndpointCell: UICollectionViewCell, StopOintReusableView {
    var onToggleChanged: ((Bool) -> Void)?

    private let caseNameLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 16, weight: .semibold)
        label.textColor = StopOintMetrics.primaryTextColor
        label.numberOfLines = 1
        return label
    }()

    private let detailLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12, weight: .regular)
        label.textColor = StopOintMetrics.secondaryTextColor
        label.numberOfLines = 2
        return label
    }()

    private let toggleSwitch = UISwitch()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onToggleChanged = nil
    }

    func configure(with item: StopOintItem) {
        caseNameLabel.text = item.caseName
        detailLabel.text = "\(item.httpMethod) · \(item.path)"
        toggleSwitch.isOn = item.isEnabled
    }

    private func setupView() {
        backgroundColor = StopOintMetrics.backgroundColor
        contentView.backgroundColor = backgroundColor

        toggleSwitch.addTarget(self, action: #selector(toggleValueChanged), for: .valueChanged)

        let textStackView = UIStackView(arrangedSubviews: [caseNameLabel, detailLabel])
        textStackView.axis = .vertical
        textStackView.spacing = 4
        textStackView.alignment = .leading

        let containerStackView = UIStackView(arrangedSubviews: [textStackView, toggleSwitch])
        containerStackView.axis = .horizontal
        containerStackView.alignment = .center
        containerStackView.spacing = StopOintMetrics.spacingMedium

        contentView.addSubview(containerStackView)
        containerStackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            containerStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: StopOintMetrics.padding),
            containerStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -StopOintMetrics.padding),
            containerStackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: StopOintMetrics.spacingSmall),
            containerStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -StopOintMetrics.spacingSmall),
        ])

        textStackView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        toggleSwitch.setContentHuggingPriority(.required, for: .horizontal)
    }

    @objc private func toggleValueChanged() {
        onToggleChanged?(toggleSwitch.isOn)
    }
}
