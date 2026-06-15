//
//  StopOintReusableView.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

protocol StopOintReusableView {
    static var reuseIdentifier: String { get }
}

extension StopOintReusableView {
    static var reuseIdentifier: String {
        String(describing: Self.self)
    }
}

extension UICollectionView {
    func registerStopOintCell<T: UICollectionViewCell>(_ type: T.Type) where T: StopOintReusableView {
        register(type, forCellWithReuseIdentifier: type.reuseIdentifier)
    }

    func registerStopOintHeader<T: UICollectionReusableView>(_ type: T.Type) where T: StopOintReusableView {
        register(
            type,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: type.reuseIdentifier
        )
    }

    func dequeueStopOintCell<T: UICollectionViewCell>(for indexPath: IndexPath) -> T where T: StopOintReusableView {
        guard let cell = dequeueReusableCell(withReuseIdentifier: T.reuseIdentifier, for: indexPath) as? T else {
            fatalError("Could not dequeue cell with identifier: \(T.reuseIdentifier)")
        }
        return cell
    }

    func dequeueStopOintSupplementaryView<T: UICollectionReusableView>(
        ofKind kind: String,
        for indexPath: IndexPath
    ) -> T where T: StopOintReusableView {
        guard let view = dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: T.reuseIdentifier,
            for: indexPath
        ) as? T else {
            fatalError("Could not dequeue supplementary view with identifier: \(T.reuseIdentifier)")
        }
        return view
    }
}
