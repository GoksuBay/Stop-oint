//
//  StopOintProtocols.swift
//  StopOintMacros
//
//  Created by Goksu Bayram on 10.06.2026.
//

import Foundation

public protocol StopOintIdentifiable {
    static var endpointCategoryName: String { get }
    var endpointCaseName: String { get }
}

public extension StopOintIdentifiable {
    static var endpointCategoryName: String {
        String(describing: Self.self)
    }

    var endpointCaseName: String {
        let mirror = Mirror(reflecting: self)
        guard mirror.displayStyle == .enum else {
            return String(describing: self)
        }

        if let label = mirror.children.first?.label {
            return label
        }

        return String(describing: self)
    }

    var stopointEndpointID: String {
        "\(Self.endpointCategoryName).\(endpointCaseName)"
    }
}

public protocol StopOintCatalogProvider: StopOintIdentifiable {
    static var endpointDisplayName: String { get }
    static var endpointSamples: [Self] { get }
}
