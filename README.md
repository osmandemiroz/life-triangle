<div align="center">

<img src="life-triangle/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="120" height="120" alt="SafeZone AR icon" />

# SafeZone AR

**Scan your room before an earthquake. Know where to protect yourself when it happens.**

[![CI](https://github.com/osmandemiroz/life-triangle/actions/workflows/ci.yml/badge.svg)](https://github.com/osmandemiroz/life-triangle/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%2026%2B-000000?logo=apple&logoColor=white)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)](#tech-stack)
[![Frameworks](https://img.shields.io/badge/RoomPlan%20%7C%20ARKit%20%7C%20RealityKit-blue)](#tech-stack)
[![Privacy](https://img.shields.io/badge/network%20calls-zero-brightgreen)](#privacy)
[![Status](https://img.shields.io/badge/status-private%20preview-lightgrey)](#status)

</div>

---

## Overview

SafeZone AR is an on-device, privacy-first iOS app that helps people **prepare** for earthquakes before they happen. Using RoomPlan and LiDAR, it builds a spatial model of a room — walls, windows, doors, and furniture — then runs a deterministic safety engine over that geometry to surface **lower-hazard locations** and **visible hazards** as holographic AR overlays.

There is no backend, no account system, and no network dependency. Every scan, every calculation, and every AR overlay is produced entirely on the device.

This is not a structural-engineering tool. It cannot predict how a building will behave during an earthquake, and it never claims to. See [Safety Philosophy](#safety-philosophy) for why that distinction shaped almost every design decision in this codebase.

## Why this exists

Most earthquake-preparedness content is static — a checklist, a poster, a paragraph of advice. SafeZone AR instead asks: *what if the app actually looked at your room?* A phone with LiDAR already knows where the windows are, how tall the bookshelf is, and whether a table is close enough to reach without crossing the room. That's a preparedness advantage worth building for, as long as the app is honest about the difference between *"we can see this object"* and *"this location is safe."*

## Key Features

### Prepare Mode
- **Guided RoomPlan scanning** with live coaching (`RoomCaptureView` + `RoomCaptureSession`), wall/object counters, and a scan-quality indicator.
- **3D dollhouse review** of the scanned room built directly from captured geometry — no server round-trip.
- **Explicit user verification** for every judgment computer vision can't make on its own: *is this table sturdy? is this cabinet anchored? is this TV wall-mounted?* Nothing is silently treated as confirmed.
- **Manual AR hazard placement** for objects RoomPlan and LiDAR are unreliable around — mirrors, glass furniture, hanging decor.

### AR Safety Map
- Holographic **protection zones** (emerald) and **hazard volumes** (amber/red) rendered in place over the real room with RealityKit, with depth occlusion when scene reconstruction is available.
- **World-map relocalization** (`ARWorldMap`) so a saved room's overlays reattach correctly on a later visit — and stay hidden entirely if relocalization can't be confirmed, rather than being placed at guessed coordinates.
- Tap any zone for a **"Why this location?"** explanation: the specific reasons it was recommended, the caveats that still apply, and the limits of what the app can actually know.

### Earthquake Mode
- A single, huge, offline, always-available **Drop · Cover · Hold On** screen — never gated behind a scan, never requiring the camera.
- Surfaces a previously saved protection point only as a reference, with an explicit reminder not to cross the room during shaking.

### Preparedness Dashboard
- **Prepare Home** checklist of established hazard-reduction actions (anchoring furniture, securing shelving, keeping exits clear).
- **Practice drill** for the Drop/Cover/Hold On sequence with restrained haptic cues.
- **Sources** screen crediting AFAD, FEMA, the American Red Cross, and the Earthquake Country Alliance, with a transparent note on where guidance (like the "Triangle of Life") is contested and why this app doesn't rely on it.

### Limited Safety Mode
On devices without LiDAR, the app never fakes automatic spatial detection. It falls back honestly to the checklist, the drill, and manual hazard marking — clearly labeled as a reduced-confidence mode.

## Safety Philosophy

The single most important constraint on this project: **the phone cannot know whether a location will survive a collapsing building**, and the app must never imply that it can.

Concretely, this means:

- No "survival guaranteed," no "structurally safe," no "life triangle" language anywhere in the product.
- No fabricated confidence numbers — no `93% safe`. Every recommendation uses categorical labels (**Recommended / Potential / Needs Review / Avoid**) and a separately-labeled *detection confidence*, which is never conflated with a safety score.
- Every recommendation and every hazard is **explainable**: a real list of reasons and warnings, not a single computed boolean.
- Anything the app cannot determine — table sturdiness, wall type, anchoring, LiDAR availability — routes to an explicit `unknown` / `needsVerification` state. It is never silently upgraded to "confirmed."
- Geometric thresholds (window clearance, tipping margins) are centralized in one file and documented as **conservative internal heuristics**, not official standards — because no cited authority publishes a universal numeric clearance distance.
- If no protection candidate survives filtering, the app says so — *"No recommended protection location could be identified from this scan"* — and falls back to Drop, Cover, Hold On. It never renders a synthetic green zone to avoid an empty state.

Behavioral guidance follows established Drop/Cover/Hold On (Çök/Kapan/Tutun) practice from AFAD, FEMA, the American Red Cross, and the Earthquake Country Alliance — see the in-app Sources screen for details and caveats.

## Privacy

- All camera, LiDAR, and AR processing happens on-device.
- Room scans, dimensions, and photos are never uploaded — there is no server to upload them to.
- No account system, no analytics SDK, no ad SDK, no tracking.
- The codebase contains zero networking calls (`grep -r "URLSession"` returns nothing) — this isn't a policy, it's a fact you can verify by reading the code.

## Tech Stack

| Layer | Frameworks |
|---|---|
| UI | SwiftUI, Swift Charts-free custom components, `@Observable` |
| Room understanding | RoomPlan (`RoomCaptureSession`, `RoomCaptureView`) |
| Spatial tracking & reconstruction | ARKit (scene reconstruction, world maps, raycasting) |
| Rendering | RealityKit (`ARView`, holographic overlays, `RealityView`-free dollhouse renderer) |
| Persistence | SwiftData (local-only, no CloudKit sync) |
| Haptics | Core Haptics |
| Concurrency | Swift structured concurrency, `@MainActor` by default (Swift 6 approachable concurrency) |
| Object detection extensibility | A `ObjectDetecting` protocol ready for a bundled Core ML model — none is bundled or invented; RoomPlan + manual confirmation are the baseline |

No third-party dependencies. No Swift Package dependencies beyond what Apple ships in the SDK.

## Architecture

The Safety and Hazard engines are deliberately isolated from SwiftUI and SwiftData — they operate on plain, `Sendable`, `nonisolated` value types, which is what makes them unit-testable without mocking a `ModelContext` or a UIKit view:

```
RoomPlan capture → RoomPersistenceService (maps to plain value types)
                          │
                          ▼
              SafetyAssessmentEngine.assess(_:)
              ├── ProtectionCandidateGenerator   (tables, confirmed interior walls, manual points)
              ├── HazardAssessmentEngine         (windows, tip-prone furniture, TV, stove/oven/fireplace, stairs)
              └── SpatialIntersectionEngine      (real 2D oriented-rectangle SAT intersection + clearance)
                          │
                          ▼
              ProtectionZoneResult / HazardZoneResult
                          │
                          ▼
        SwiftData persistence  ──────────────►  RealityKit AR renderers
```

```
life-triangle/
├── App/                 Root navigation, onboarding gate
├── Models/               SwiftData models + plain geometry/domain value types
├── Safety/               SafetyAssessmentEngine, HazardAssessmentEngine, spatial math, heuristics
├── Services/              RoomScanManager, ARSessionManager, RoomPersistenceService, CompatibilityChecker
├── AR/                   RealityKit renderers, AR views, world relocalization
├── Features/              One folder per screen: Onboarding, Home, Scan, Review, Verification,
│                          SafetyMap, Preparedness, Emergency, Settings
├── Components/            Shared SwiftUI building blocks
└── Resources/             Localizable.xcstrings (English + Turkish)
```

## Requirements

| | |
|---|---|
| **Full spatial scanning** | iPhone/iPad with a LiDAR scanner (iPhone 12 Pro or later Pro models, recent iPad Pro) |
| **Limited Safety Mode** | Any iOS device running iOS 26+ — checklist, drill, and manual hazard marking still work |
| **Xcode** | 26 or later |
| **iOS deployment target** | 26.0 |

RoomPlan and AR world tracking require physical hardware — the Simulator can compile and run the UI, but cannot perform a real scan or relocalize an `ARWorldMap`.

## Getting Started

```bash
git clone https://github.com/osmandemiroz/life-triangle.git
cd life-triangle
open life-triangle.xcodeproj
```

Select a physical, LiDAR-capable device as the run destination and build. No API keys, no `.env` file, no configuration step — the app has nothing to configure.

## Testing

The Safety and Hazard engines are pure, `nonisolated` logic and run without any device, simulator hardware, or SwiftData context:

```bash
xcodebuild test \
  -project life-triangle.xcodeproj \
  -scheme life-triangle \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:life-triangleTests
```

## Continuous Integration

Every push and pull request to `main` runs through [`.github/workflows/ci.yml`](.github/workflows/ci.yml) on a macOS GitHub Actions runner:

1. Resolves the latest stable Xcode and an available iPhone simulator on the runner.
2. Builds the app in both **Debug** and **Release** configurations for iOS Simulator.
3. Runs the full `life-triangleTests` suite against the Debug build and uploads the `.xcresult` bundle as an artifact.

No signing, certificates, or secrets are required — the pipeline builds and tests against the Simulator only. Archiving and TestFlight/App Store delivery are intentionally not automated yet, since that requires provisioning this repository with real Apple Developer signing credentials.

Coverage includes the full decision matrix a safety engine like this needs: a sturdy confirmed table is recommended, the same table next to a window or an unanchored cabinet is downgraded or rejected, a glass table is never accepted as verified cover, stairs and doorways are never auto-recommended, low-confidence detections are never silently treated as confirmed, and a room with no viable candidate returns an explicit warning rather than a fabricated zone.

## Localization

Fully localized in **English** and **Turkish** via a String Catalog (`Resources/Localizable.xcstrings`), including the core behavioral guidance in both languages:

| English | Turkish |
|---|---|
| Drop · Cover · Hold On | Çök · Kapan · Tutun |
| Recommended Protection Zone | Önerilen Korunma Alanı |
| Not a Structural Assessment | Yapısal Değerlendirme Değildir |

## Status

Private preview. Core scanning, safety engine, AR rendering, and the full navigation flow are implemented and build cleanly; on-device LiDAR scanning and AR relocalization have not yet been validated against physical hardware.

## Disclaimer

SafeZone AR is a preparedness aid. It evaluates visible room geometry and objects but cannot assess a building's structural integrity or predict how a building will behave during an earthquake. It is not endorsed by AFAD, FEMA, the American Red Cross, or the Earthquake Country Alliance. Follow instructions from local emergency authorities.
