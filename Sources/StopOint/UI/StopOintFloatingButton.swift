//
//  StopOintFloatingButton.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

final class StopOintFloatingButton: UIControl, UIGestureRecognizerDelegate {
    var onTap: (() -> Void)?

    private let iconImageView = UIImageView()
    private var panGestureRecognizer: UIPanGestureRecognizer!
    private var panStartCenter: CGPoint = .zero
    private var didMoveDuringPan = false
    private var attachedEdge: HorizontalEdge = .right
    private var lastContainerSize: CGSize = .zero

    private enum Constants {
        static let size: CGFloat = 36
        static let iconSize: CGFloat = 15
        static let edgeInset: CGFloat = 10
        static let defaultBottomInset: CGFloat = 100
    }

    private enum HorizontalEdge: String {
        case left
        case right
    }

    override init(frame: CGRect) {
        super.init(frame: CGRect(origin: .zero, size: CGSize(width: Constants.size, height: Constants.size)))
        setupView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func restorePosition(in container: UIView) {
        let defaults = UserDefaults.standard
        attachedEdge = Self.loadAttachedEdge(
            from: defaults,
            fallbackCenterX: defaults.object(forKey: StopOintStorageKey.floatingButtonCenterX) as? CGFloat
        )

        let savedY = defaults.object(forKey: StopOintStorageKey.floatingButtonCenterY) as? CGFloat
        let targetY: CGFloat

        if let savedY {
            targetY = savedY
        } else {
            let safeArea = container.safeAreaInsets
            targetY = container.bounds.height - safeArea.bottom - Constants.defaultBottomInset
        }

        center = targetCenter(for: attachedEdge, y: targetY, in: container)
        lastContainerSize = container.bounds.size
        persistPosition(in: container)
    }

    func relayoutForBoundsChange(in container: UIView, animated: Bool = false) {
        guard container.bounds.width > 0, container.bounds.height > 0 else { return }
        guard container.bounds.size != lastContainerSize else { return }

        lastContainerSize = container.bounds.size
        snapToEdge(attachedEdge, in: container, animated: animated)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.width / 2
    }

    private func setupView() {
        backgroundColor = UIColor.black.withAlphaComponent(0.88)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 5
        layer.shadowOffset = CGSize(width: 0, height: 2)

        iconImageView.image = UIImage(systemName: "network")
        iconImageView.tintColor = .white
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.isUserInteractionEnabled = false
        addSubview(iconImageView)

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconImageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: Constants.iconSize),
            iconImageView.heightAnchor.constraint(equalToConstant: Constants.iconSize),
        ])

        panGestureRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGestureRecognizer.cancelsTouchesInView = false
        panGestureRecognizer.delegate = self
        addGestureRecognizer(panGestureRecognizer)

        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    }

    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
    ) -> Bool {
        true
    }

    @objc private func handleTap() {
        guard !didMoveDuringPan else { return }
        onTap?()
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview else { return }

        switch gesture.state {
        case .began:
            panStartCenter = center
            didMoveDuringPan = false
        case .changed:
            let translation = gesture.translation(in: superview)
            if hypot(translation.x, translation.y) > 4 {
                didMoveDuringPan = true
            }
            center = clampedCenter(
                CGPoint(x: panStartCenter.x + translation.x, y: panStartCenter.y + translation.y),
                in: superview
            )
        case .ended, .cancelled:
            snapToNearestHorizontalEdge(in: superview, animated: true) { [weak self] in
                guard let self else { return }
                if !self.didMoveDuringPan {
                    self.onTap?()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    self.didMoveDuringPan = false
                }
            }
        default:
            break
        }
    }

    private func snapToNearestHorizontalEdge(
        in container: UIView,
        animated: Bool,
        completion: (() -> Void)? = nil
    ) {
        attachedEdge = center.x < container.bounds.width / 2 ? .left : .right
        snapToEdge(attachedEdge, in: container, animated: animated, completion: completion)
    }

    private func snapToEdge(
        _ edge: HorizontalEdge,
        in container: UIView,
        animated: Bool,
        completion: (() -> Void)? = nil
    ) {
        attachedEdge = edge
        let targetCenter = targetCenter(for: edge, y: center.y, in: container)

        guard animated else {
            center = targetCenter
            persistPosition(in: container)
            completion?()
            return
        }

        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.82,
            initialSpringVelocity: 0.6,
            options: [.curveEaseOut, .allowUserInteraction]
        ) { [weak self] in
            self?.center = targetCenter
        } completion: { [weak self] _ in
            guard let self else { return }
            self.persistPosition(in: container)
            completion?()
        }
    }

    private func targetCenter(for edge: HorizontalEdge, y: CGFloat, in container: UIView) -> CGPoint {
        let safeArea = container.safeAreaInsets
        let halfSize = Constants.size / 2
        let targetX: CGFloat

        switch edge {
        case .left:
            targetX = safeArea.left + Constants.edgeInset + halfSize
        case .right:
            targetX = container.bounds.width - safeArea.right - Constants.edgeInset - halfSize
        }

        return clampedCenter(CGPoint(x: targetX, y: y), in: container)
    }

    private func clampedCenter(_ point: CGPoint, in container: UIView) -> CGPoint {
        let safeArea = container.safeAreaInsets
        let halfSize = Constants.size / 2
        let minX = safeArea.left + halfSize
        let maxX = container.bounds.width - safeArea.right - halfSize
        let minY = safeArea.top + halfSize
        let maxY = container.bounds.height - safeArea.bottom - halfSize

        return CGPoint(
            x: min(max(point.x, minX), maxX),
            y: min(max(point.y, minY), maxY)
        )
    }

    private func persistPosition(in container: UIView) {
        let defaults = UserDefaults.standard
        defaults.set(attachedEdge.rawValue, forKey: StopOintStorageKey.floatingButtonEdge)
        defaults.set(center.y, forKey: StopOintStorageKey.floatingButtonCenterY)
        defaults.set(center.x, forKey: StopOintStorageKey.floatingButtonCenterX)
        lastContainerSize = container.bounds.size
    }

    private static func loadAttachedEdge(from defaults: UserDefaults, fallbackCenterX: CGFloat?) -> HorizontalEdge {
        if let edgeValue = defaults.string(forKey: StopOintStorageKey.floatingButtonEdge),
           let edge = HorizontalEdge(rawValue: edgeValue)
        {
            return edge
        }

        if let fallbackCenterX {
            let screenMidX = UIScreen.main.bounds.width / 2
            return fallbackCenterX < screenMidX ? .left : .right
        }

        return .right
    }
}
