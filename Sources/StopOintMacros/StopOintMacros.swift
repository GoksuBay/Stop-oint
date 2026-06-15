//
//  StopOintMacros.swift
//  StopOintMacros
//
//  Created by Goksu Bayram on 10.06.2026.
//

// Re-export the runtime so a single `import StopOintMacros` brings in the
// catalog protocols (`StopOintCatalogProvider`, `StopOintIdentifiable`) that
// the generated extension conforms to.
@_exported import StopOint

@attached(
    extension,
    conformances: StopOintCatalogProvider,
    names: named(endpointDisplayName),
    named(endpointSamples)
)
public macro StopOintCatalog(_ displayName: String) =
    #externalMacro(module: "StopOintMacrosPlugin", type: "StopOintCatalogMacro")
