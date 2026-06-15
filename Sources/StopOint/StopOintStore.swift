//
//  StopOintStore.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import Foundation

public protocol StopOintStoreProtocol: AnyObject {
    func isEnabled(id: String) -> Bool
    func setEnabled(id: String, isEnabled: Bool)
    func resetAll()
}

public final class StopOintStore: StopOintStoreProtocol {
    public static let shared = StopOintStore()

    private let userDefaults: UserDefaults
    private let storageKey: String
    private var disabledEndpointIDs: Set<String>
    private let lock = NSLock()

    public init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = StopOintStorageKey.disabledEndpoints
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey

        if let storedIDs = userDefaults.array(forKey: storageKey) as? [String] {
            disabledEndpointIDs = Set(storedIDs)
        } else {
            disabledEndpointIDs = []
        }
    }

    public func isEnabled(id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return !disabledEndpointIDs.contains(id)
    }

    public func setEnabled(id: String, isEnabled: Bool) {
        lock.lock()
        if isEnabled {
            disabledEndpointIDs.remove(id)
        } else {
            disabledEndpointIDs.insert(id)
        }
        persistLocked()
        lock.unlock()
    }

    public func resetAll() {
        lock.lock()
        disabledEndpointIDs.removeAll()
        persistLocked()
        lock.unlock()
    }

    private func persistLocked() {
        userDefaults.set(Array(disabledEndpointIDs), forKey: storageKey)
    }
}
