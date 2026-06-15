//
//  StopOintTargetType.swift
//  StopOint
//
//  Created by Goksu Bayram on 10.06.2026.
//

import StopOintMacros
import Foundation
import Moya

public protocol StopOintTargetType {
    var path: String { get }
    var method: Moya.Method { get }
}

public extension StopOintIdentifiable {
    var isStopointEnabled: Bool {
        guard StopOintConfiguration.isEnabled() else {
            return true
        }

        return StopOintStore.shared.isEnabled(id: stopointEndpointID)
    }
}
