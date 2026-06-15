//
//  StopOintModels.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import Foundation

public struct StopOintDefinition: Equatable, Sendable {
    public let caseName: String
    public let path: String
    public let httpMethod: String

    public init(caseName: String, path: String, httpMethod: String) {
        self.caseName = caseName
        self.path = path
        self.httpMethod = httpMethod
    }

    public func identifier(category: String) -> String {
        "\(category).\(caseName)"
    }
}

public struct StopOintItem: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let caseName: String
    public let path: String
    public let httpMethod: String
    public var isEnabled: Bool

    public init(
        id: String,
        caseName: String,
        path: String,
        httpMethod: String,
        isEnabled: Bool
    ) {
        self.id = id
        self.caseName = caseName
        self.path = path
        self.httpMethod = httpMethod
        self.isEnabled = isEnabled
    }
}

public struct StopOintCategory: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public var endpoints: [StopOintItem]

    public init(id: String, displayName: String, endpoints: [StopOintItem]) {
        self.id = id
        self.displayName = displayName
        self.endpoints = endpoints
    }
}
