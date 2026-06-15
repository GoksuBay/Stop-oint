//
//  StopOintMacros.swift
//  StopOintMacros
//
//  Created by Goksu Bayram on 10.06.2026.
//

@attached(
    extension,
    conformances: StopOintCatalogProvider,
    names: named(endpointDisplayName),
    named(endpointSamples)
)
public macro StopOintCatalog(_ displayName: String) =
    #externalMacro(module: "StopOintMacrosPlugin", type: "StopOintCatalogMacro")
