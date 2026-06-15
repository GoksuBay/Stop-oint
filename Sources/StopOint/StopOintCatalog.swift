//
//  StopOintCatalog.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import StopOintMacros
import Foundation

public protocol StopOintServiceProtocol {
    func categories() -> [StopOintCategory]
    func setEndpointEnabled(id: String, isEnabled: Bool)
    func isEndpointEnabled(id: String) -> Bool
    func resetAllEndpoints()
}

public final class StopOintService: StopOintServiceProtocol {
    public static let shared = StopOintService()

    private let store: StopOintStoreProtocol

    public init(store: StopOintStoreProtocol = StopOintStore.shared) {
        self.store = store
    }

    public func categories() -> [StopOintCategory] {
        StopOintCatalog.categories(store: store)
    }

    public func setEndpointEnabled(id: String, isEnabled: Bool) {
        store.setEnabled(id: id, isEnabled: isEnabled)
    }

    public func isEndpointEnabled(id: String) -> Bool {
        store.isEnabled(id: id)
    }

    public func resetAllEndpoints() {
        store.resetAll()
    }
}

public enum StopOintCatalog {
    public static func register<Provider: StopOintCatalogProvider & StopOintTargetType>(
        _ provider: Provider.Type
    ) {
        StopOintCatalogRegistration.note(provider)
    }

    public static func categories(store: StopOintStoreProtocol = StopOintStore.shared) -> [StopOintCategory] {
        let types = StopOintCatalogRegistration.allProviderTypes
            .compactMap { $0 as? (StopOintCatalogProvider & StopOintTargetType).Type }

        return types
            .map { makeCategory(from: $0, store: store) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private static func makeCategory<Provider: StopOintCatalogProvider & StopOintTargetType>(
        from provider: Provider.Type,
        store: StopOintStoreProtocol
    ) -> StopOintCategory {
        let categoryName = provider.endpointCategoryName
        let endpoints = provider.endpointSamples.map { sample in
            let identifier = "\(categoryName).\(sample.endpointCaseName)"
            return StopOintItem(
                id: identifier,
                caseName: sample.endpointCaseName,
                path: sample.path,
                httpMethod: sample.method.rawValue.uppercased(),
                isEnabled: store.isEnabled(id: identifier)
            )
        }

        return StopOintCategory(
            id: categoryName,
            displayName: provider.endpointDisplayName,
            endpoints: endpoints
        )
    }
}
