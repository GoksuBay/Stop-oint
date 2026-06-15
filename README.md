# Stop-oint

[![Swift](https://img.shields.io/badge/Swift-6.0-orange?style=flat-square)](https://img.shields.io/badge/Swift-6.0_6.1_6.2-Orange?style=flat-square)
[![Platforms](https://img.shields.io/badge/Platforms-iOS-yellowgreen?style=flat-square)](https://img.shields.io/badge/Platforms-iOS?style=flat-square)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange?style=flat-square)](https://img.shields.io/badge/Swift_Package_Manager-compatible-green?style=flat-square)

**Stop-oint** is a Swift Package for iOS that helps you debug network layers during development. It lets you browse API endpoints by category, toggle them on or off at runtime, and block disabled requests before they leave the app.

> **Pre-release:** This package is under active development and is not yet a stable full release. APIs, behavior, and integration steps may change in future versions.

> Named after the idea of a *stop point* — a checkpoint where you decide whether a request should proceed.

---

## Features

- **Catalog by category** — Groups endpoints by API enum
- **Per-endpoint toggle** — Disable individual endpoints without recompiling
- **Network blocking** — Disabled endpoints are rejected before the request is sent
- **Floating debug button** — Draggable overlay button (non-production builds only)
- **Search** — Filter endpoints by name, path, method, or category
- **Two integration styles** — Use the optional `@StopOintCatalog` Swift macro, *or* stay fully macro-free with a build-time code generator (CI-friendly, no macro trust prompt)
- **Persistent state** — Toggle and button position survive app restarts via `UserDefaults`

---

## Requirements

- iOS 16+
- Swift 6.0+
- [Moya](https://github.com/Moya/Moya) 15+

---

## Installation

### Swift Package Manager

Add the local package (or remote URL when published) to your Xcode project:

```
Packages/Stop-oint
```

Link the product(s) you need to your app target:

| Product | Purpose | Required? |
|---------|---------|-----------|
| `StopOint` | Runtime library (UI, catalog, store, protocols) | Always |
| `StopOintMacros` | Optional compile-time macro (`@StopOintCatalog`) | Only for the macro integration style |

`StopOint` is self-contained: it owns the `StopOintCatalogProvider` / `StopOintIdentifiable` protocols, so you can integrate **without** linking `StopOintMacros` at all (see [Macro-free integration](#macro-free-integration-recommended-for-ci)).

> **Note:** The package folder is named `Stop-oint`, but Swift module names are `StopOint` and `StopOintMacros` (identifiers cannot contain hyphens).

---

## Quick Start

### 1. Annotate API enums

Pick **one** of the two integration styles below.

**a) Macro style** (link `StopOintMacros`):

```swift
import StopOintMacros
import Moya

@StopOintCatalog("Home")
enum HomeApi: BaseTargetType {
    case getList
    case getPhoto
    // ...
}
```

**b) Macro-free style** (link only `StopOint`) — mark the enum with a comment that the generator reads:

```swift
import Moya

// stopoint:catalog "Home"
enum HomeApi: BaseTargetType {
    case getList
    case getPhoto
    // ...
}
```

Either way the result is the same: a `StopOintCatalogProvider` conformance with `endpointDisplayName` and `endpointSamples`. The macro-free style is described in [Macro-free integration](#macro-free-integration-recommended-for-ci).

### 2. Bridge your target type

```swift
import StopOint

protocol BaseTargetType: TargetType, StopOintTargetType {
    // ...
}

extension BaseTargetType {
    var stopointEndpointID: String? {
        (self as? StopOintIdentifiable)?.stopointEndpointID
    }

    var isStopointEnabled: Bool {
        guard let identifiable = self as? StopOintIdentifiable else { return true }
        return identifiable.isStopointEnabled
    }
}
```

### 3. Guard requests in NetworkManager

```swift
import StopOint

private func disabledEndpointID(for target: BaseTargetType) -> String? {
    guard !target.isStopointEnabled,
          let id = target.stopointEndpointID else { return nil }
    return id
}
```

### 4. Bootstrap in the app

Registration lives in the **host app**, not the package:

```swift
import StopOint

enum StopOintBootstrap {
    static func configure() {
        StopOintCatalog.register(HomeApi.self)
        StopOintCatalog.register(UserDetailsApi.self)
        // ... register each annotated API enum
    }
}
```

Call from `AppDelegate`:

```swift
StopOintBootstrap.configure()
```

### 5. Show the overlay

```swift
import StopOint

// SceneDelegate
StopOintOverlayManager.shared.installIfNeeded(in: windowScene)

// AppDelegate (on terminate / background)
StopOintOverlayManager.shared.hide()
```

Both the macro and the generator use `.stopointSample` as the placeholder for
non-primitive associated values (see `StopOintSampleConvertible`).

---

## Macro-free integration (recommended for CI)

Swift macros require Xcode's *Trust & Enable* approval the first time they expand,
which cannot be clicked in headless CI ("*Macro … must be enabled before it can be
used*"). To avoid this entirely, skip `@StopOintCatalog` and generate the
conformances at build time instead.

**1. Mark each API enum** with a comment marker instead of the macro:

```swift
// stopoint:catalog "Home"
enum HomeApi: BaseTargetType { ... }
```

**2. Use the bundled generator.** The script
`Scripts/generate-stopoint-catalog.py` ships **inside this package**, so you don't
copy it into your app — the build reads it straight from the resolved SPM checkout.
It scans a source directory for `// stopoint:catalog "…"` markers and writes a single
`StopOintGenerated.swift` containing the `StopOintCatalogProvider` conformances plus
a `StopOintGenerated.registerAll()` entry point.

```bash
python3 generate-stopoint-catalog.py <SOURCE_DIR> [OUTPUT_FILE]
# or via environment: STOPOINT_SOURCE_DIR / STOPOINT_OUTPUT_FILE
```

**3. Run it from a Run Script build phase** placed *before* "Compile Sources". The
phase locates the script in the SPM checkout and points it at your app's sources:

```sh
CHECKOUTS="${BUILD_DIR%/Build/*}/SourcePackages/checkouts"
SCRIPT="$CHECKOUTS/Stop-oint/Scripts/generate-stopoint-catalog.py"
[ -f "$SCRIPT" ] || SCRIPT=$(ls "$CHECKOUTS"/*/Scripts/generate-stopoint-catalog.py 2>/dev/null | head -n 1)
[ -f "$SCRIPT" ] || { echo "warning: Stop-oint generator not found; skipping"; exit 0; }
python3 "$SCRIPT" "${SRCROOT}/YourApp" "${SRCROOT}/YourApp/Generated/StopOintGenerated.swift"
```

> Commit the generated `StopOintGenerated.swift` once so the project still builds
> before the first script run (e.g. on a clean checkout where packages resolve after
> the phase list is read).

**4. Register from your bootstrap** using the generated entry point:

```swift
import StopOint

enum StopOintBootstrap {
    static func configure() {
        StopOintConfiguration.isEnabled = { /* non-prod only */ true }
        StopOintGenerated.registerAll()
    }
}
```

With this style the app links only `StopOint` — `StopOintMacros` and the macro
plugin are never part of the app's dependency graph, so there is no trust prompt.

---

## Architecture

```
Stop-oint/
├── StopOint/              # Self-contained runtime library
│   ├── StopOintProtocols          # StopOintCatalogProvider / StopOintIdentifiable
│   ├── StopOintCatalog            # Registration & category building
│   ├── StopOintCatalogRegistration
│   ├── StopOintStore              # Persisted disabled endpoint IDs
│   ├── StopOintConfiguration
│   ├── StopOintSampleConvertible
│   └── UI/                        # Floating button, list, overlay window
├── StopOintMacros/        # Optional macro; depends on & re-exports StopOint
└── StopOintMacrosPlugin/  # Macro implementation
```

---

## Configuration

| API | Description |
|-----|-------------|
| `StopOintConfiguration.isEnabled` | Closure returning whether debug tooling is active. Default: `{ true }`. |
| `StopOintCatalog.register(_:)` | Register an API enum for the catalog. |
| `StopOintOverlayManager.shared` | Manages the floating button and debug panel. |

---

## License

MIT License

Copyright (c) 2026 Goksu Bayram

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

---

## Author

Goksu Bayram — 10.06.2026
