//
//  StopOintOverlayManager.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import UIKit

@MainActor
public final class StopOintOverlayManager: NSObject {
    public static let shared = StopOintOverlayManager()

    private var overlayWindow: StopOintPassThroughWindow?
    private var floatingButton: StopOintFloatingButton?
    private weak var installedWindowScene: UIWindowScene?

    private override init() {
        super.init()
    }

    public func installIfNeeded(in windowScene: UIWindowScene? = nil) {
        guard StopOintConfiguration.isEnabled() else { return }

        guard let windowScene = windowScene ?? Self.activeWindowScene() else {
            scheduleInstallRetry()
            return
        }

        if installedWindowScene === windowScene,
           let overlayWindow,
           let floatingButton,
           floatingButton.superview != nil,
           !overlayWindow.isHidden
        {
            overlayWindow.isHidden = false
            return
        }

        tearDown()

        let overlayWindow = StopOintPassThroughWindow(windowScene: windowScene)
        overlayWindow.windowLevel = .alert + 2
        overlayWindow.backgroundColor = .clear

        let rootViewController = StopOintOverlayRootViewController()
        overlayWindow.rootViewController = rootViewController
        overlayWindow.isHidden = false

        let button = StopOintFloatingButton()
        button.onTap = { [weak self] in
            self?.presentStopOintPanel(from: button)
        }

        rootViewController.floatingButton = button
        rootViewController.view.addSubview(button)
        rootViewController.view.layoutIfNeeded()
        button.restorePosition(in: rootViewController.view)

        self.overlayWindow = overlayWindow
        floatingButton = button
        installedWindowScene = windowScene
    }

    public func hide() {
        tearDown()
    }

    private func tearDown() {
        floatingButton?.removeFromSuperview()
        floatingButton = nil
        overlayWindow?.isHidden = true
        overlayWindow?.rootViewController = nil
        overlayWindow = nil
        installedWindowScene = nil
    }

    private func scheduleInstallRetry() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.installIfNeeded()
        }
    }

    private static func activeWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
    }

    private func presentStopOintPanel(from sourceView: UIView) {
        guard let presenter = overlayWindow?.rootViewController else { return }

        if let presentedViewController = presenter.presentedViewController {
            presentedViewController.dismiss(animated: true)
            return
        }

        let stopOintViewController = StopOintViewController()
        let navigationController = UINavigationController(rootViewController: stopOintViewController)

        let popoverWidth: CGFloat = 440
        let popoverHeight = min(680, UIScreen.main.bounds.height * 0.85)
        navigationController.preferredContentSize = CGSize(width: popoverWidth, height: popoverHeight)

        if UIDevice.current.userInterfaceIdiom == .pad {
            navigationController.modalPresentationStyle = .popover
            if let popover = navigationController.popoverPresentationController {
                popover.sourceView = sourceView
                popover.sourceRect = sourceView.bounds
                popover.permittedArrowDirections = [.any]
                popover.delegate = self
            }
        } else {
            navigationController.modalPresentationStyle = .pageSheet
            navigationController.sheetPresentationController?.detents = [.medium(), .large()]
            navigationController.sheetPresentationController?.prefersGrabberVisible = true
        }

        presenter.present(navigationController, animated: true)
    }
}

extension StopOintOverlayManager: UIPopoverPresentationControllerDelegate {
    public func adaptivePresentationStyle(for _: UIPresentationController) -> UIModalPresentationStyle {
        .none
    }
}

private final class StopOintPassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hitView = super.hitTest(point, with: event)
        if hitView === rootViewController?.view {
            return nil
        }
        return hitView
    }
}

private final class StopOintOverlayRootViewController: UIViewController {
    weak var floatingButton: StopOintFloatingButton?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        floatingButton?.relayoutForBoundsChange(in: view, animated: false)
    }

    override func viewWillTransition(
        to size: CGSize,
        with coordinator: UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)

        coordinator.animate(alongsideTransition: { [weak self] _ in
            guard let self, let floatingButton else { return }
            floatingButton.relayoutForBoundsChange(in: self.view, animated: false)
        }, completion: { [weak self] _ in
            guard let self, let floatingButton else { return }
            floatingButton.relayoutForBoundsChange(in: self.view, animated: true)
        })
    }
}
