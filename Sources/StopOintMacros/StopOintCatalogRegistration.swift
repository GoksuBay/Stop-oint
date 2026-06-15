//
//  StopOintCatalogRegistration.swift
//  StopOintMacros
//
//  Created by Goksu Bayram on 10.06.2026.
//

import Foundation

public enum StopOintCatalogRegistration {
    private static let lock = NSLock()
    private static var providerTypes: [ObjectIdentifier: Any.Type] = [:]

    @discardableResult
    public static func note(_ type: Any.Type) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return providerTypes.updateValue(type, forKey: ObjectIdentifier(type)) == nil
    }

    public static var allProviderTypes: [Any.Type] {
        lock.lock()
        defer { lock.unlock() }
        return Array(providerTypes.values)
    }
}
