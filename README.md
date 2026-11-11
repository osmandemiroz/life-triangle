<div align="center">

<img src="life-triangle/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="120" height="120" alt="SafeZone AR icon" />

# SafeZone AR

**Scan your room before an earthquake. Know where to protect yourself when it happens.**

[![CI](https://github.com/osmandemiroz/life-triangle/actions/workflows/ci.yml/badge.svg)](https://github.com/osmandemiroz/life-triangle/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%2018%2B-000000?logo=apple&logoColor=white)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)](#tech-stack)
[![Frameworks](https://img.shields.io/badge/RoomPlan%20%7C%20ARKit%20%7C%20RealityKit-blue)](#tech-stack)
[![Privacy](https://img.shields.io/badge/network-purchases%20only-brightgreen)](#privacy)
[![Status](https://img.shields.io/badge/status-private%20preview-lightgrey)](#status)

</div>

---

## Overview

SafeZone AR is an on-device, privacy-first iOS app that helps people **prepare** for earthquakes before they happen. Using RoomPlan and LiDAR, it builds a spatial model of a room — walls, windows, doors, and furniture — then runs a deterministic safety engine over that geometry to surface **lower-hazard locations** and **visible hazards** as holographic AR overlays.

There is no backend and no account system. Every scan, every calculation, and every AR overlay is produced entirely on the device. The only network use is the optional SafeZone Pro purchase (see [Freemium](#freemium-safezone-pro)).

This is not a structural-engineering tool. It cannot predict how a building will behave during an earthquake, and it never claims to. See [Safety Philosophy](#safety-philosophy) for why that distinction shaped almost every design decision in this codebase.

## Why this exists

Most earthquake-preparedness content is static — a checklist, a poster, a paragraph of advice. SafeZone AR instead asks: *what if the app actually looked at your room?* A phone with LiDAR already knows where the windows are, how tall the bookshelf is, and whether a table is close enough to reach without crossing the room. That's a preparedness advantage worth building for, as long as the app is honest about the difference between *"we can see this object"* and *"this location is safe."*

## Key Features

### Built for first-time users
- **Four-page onboarding** that explains the app in plain language: what it does, the three-step flow, what to do when the ground shakes, and what the app honestly cannot do.
- **Getting Started checklist** on the home screen (scan a room → answer the questions → practice the drill) that ticks itself off as you go.
- **Step progress** ("Step 2 of 4") through the whole scan → review → verify → results flow, with scanning tips before the camera opens.
- **How to Use** guide with a color legend and answers to the most common questions, reachable from the home screen and Settings.

### Prepare Mode
- **Guided RoomPlan scanning** with live coaching (`RoomCaptureView` + `RoomCaptureSession`), wall/window/object counters, a Cancel that confirms before discarding, retry on failure, and a naming step with one-tap suggestions.
- **Experimental on-device scanner (Debug builds, Settings → Developer → Scanner).** An alternative to RoomPlan built on a Core ML detector bundled in the app ([D-FINE](https://github.com/Peterande/D-FINE), Apache-2.0, pretrained on Objects365). Its detections vote on the voxels of ARKit's fused, classified LiDAR mesh, and objects come from that geometry: connected pieces named by their votes, split where they touch, and fitted with wall-aligned boxes that appear only once established. Walls, doors, and windows come from ARKit's classified planes, and stairs from their treads. It also recognizes lamps, mirrors, pictures, ceiling fixtures, and pianos, but it isn't yet as reliable as RoomPlan, so RoomPlan is the scanner the app uses. A Debug-only scan recording can be shared from the same menu and replayed offline. See [`tools/ml/README.md`](tools/ml/README.md).
- **2D floor plan and 3D dollhouse review** of the scanned room built directly from captured geometry, with a nudge to rescan when coverage is thin.
- **Explicit user verification** for every judgment computer vision can't make on its own: *is this table sturdy? is it solid, not glass or folding? is this cabinet anchored? is this TV wall-mounted? which walls are interior?* Each object gets its own card with a mini-plan showing which one is meant, and a "How do I check?" explanation. Nothing is silently treated as confirmed.
- **Manual AR markers** for hazards RoomPlan and LiDAR are unreliable around (mirrors, glass furniture, hanging decor) and for safe spots you've judged yourself — placed only after the AR session has aligned with the scanned room.

### A 3D room that looks like yours
- **Real colors, read from the camera.** While RoomPlan scans, a recorder keeps a few dozen small camera keyframes (pose, intrinsics, a downsampled image, and LiDAR depth when available — never the `ARFrame`s themselves). When the scan finishes, every object is laid out as furniture parts and points on each part's visible faces are projected into the frames that saw them; a pixel only counts when the depth sensor (or, without depth, the other scanned boxes) confirms it shows that surface. Pixels are grouped with a weighted k-means in CIE Lab so the dominant color wins over highlights and clutter — separately for a piece's body, top, fronts, legs, and upholstery, plus a palette for book spines. Walls, doors, and the floor are measured the same way.
- **Real shapes, from RoomPlan's attributes.** Round vs rectangular vs L-shaped tables, dining chairs vs stools vs swivel chairs (with or without arms and backs), rectangular vs L-shaped sofas, and cabinets vs open shelving become procedural furniture — legs, seats, backs, cushions, headboards, doors, drawers, shelves with books, appliance details — always kept inside the measured box, and turned the way a person would place them (backs against walls, headboards at the wall, chairs facing their table, sofas facing the TV).
- **A real floor.** An open patch of floor seen straight-on is rectified into a seamless, lighting-flattened texture and tiled across the floor.
- **Photo vs 3D.** The best frame is kept as the room's photo, with its camera pose, so the Review screen can draw the model from exactly that viewpoint behind a draggable before/after divider.
- Walls are cut around their windows and doors (with glass and frames), and the walls between the camera and the room fade away dollhouse-style as you orbit. The same model is shaken by the earthquake simulator; hazards are tinted by band while keeping their own materials.

### Safety Map
- **Plain-language verdict first:** "You have a protection spot — under the sturdy table", "Almost there — answer 3 questions", or an honest "No protection spot found" with what to do instead.
- **Interactive 2D floor plan** that works anywhere (no AR, no LiDAR, not even being in the room): numbered protection spots, hazard envelopes clipped to the room outline, windows, doors, a scale bar, and a legend. It auto-rotates so walls are square to the screen.
- **"Why this spot?" / "How to make it safer"** explanations for every zone: what to physically do there, the reasons it was chosen, the caveats, and practical mitigation for each hazard.
- **Holographic AR view** of the same zones in the real room with RealityKit, depth occlusion, and ARKit's coaching overlay.

### Earthquake Mode
- A huge, offline, always-available **Drop · Cover · Hold On** screen — never gated behind a scan, never requiring the camera. Presented full-screen over anything, keeps the screen awake, and announces itself to VoiceOver.
- Reachable in one tap from the home screen, from a **Home Screen quick action** (press and hold the app icon), and from **Siri, Shortcuts, and the Action button** via an App Intent.
- **Picture-first steps** drawn to match the official Earthquake Country Alliance (Great ShakeOut) graphics: Drop · Cover · Hold On indoors, Lock · Cover · Hold On in a wheelchair, and a single clear panel for bed, outdoors, and driving. The same vector pictograms (`ProtectiveActionPictogram`) illustrate the drill, onboarding, the Life Triangle guide, and each protection spot's "What to do here" — offline, crisp at any size, light and dark.
- **Situation-specific guidance** (indoors, in bed, wheelchair, outdoors, driving), a **flashlight** toggle, your saved spots per room with a reminder never to cross the room, and an **after-shaking checklist** (aftershocks, gas, trapped, texting).

### Preparedness & learning
- **Practice drill:** a timed Drop → Cover → Hold On run-through (20 s or 60 s hold) with haptic and VoiceOver cues, tracking when you last practiced.
- **Prepare Home** checklist of 12 established hazard-reduction and readiness actions, each with a one-line "how".
- **Life Triangle or Drop, Cover, Hold On?** — a dedicated guide to the "triangle of life" (*yaşam üçgeni*) people often ask about: what it is, why AFAD, FEMA, the American Red Cross, and the Earthquake Country Alliance teach Drop, Cover, Hold On instead, what to do wherever you are, common mistakes, and how SafeZone's protection spots relate.
- **Sources** screen crediting those organizations, with transparent notes on contested guidance and on the app's own distance heuristics.

### Limited Safety Mode
On devices without LiDAR, the app never fakes automatic spatial detection. It falls back honestly to the checklist, the drill, and manual hazard marking — clearly labeled as a reduced-confidence mode.

## Safety Philosophy

The single most important constraint on this project: **the phone cannot know whether a location will survive a collapsing building**, and the app must never imply that it can.

Concretely, this means:

- No "survival guaranteed," no "structurally safe" claims, and the app never recommends "life triangle" positions. The Life Triangle guide exists to explain the concept people search for and why established organizations teach Drop, Cover, Hold On instead.
- No fabricated confidence numbers — no `93% safe`. Every recommendation uses categorical labels (**Recommended / Potential / Needs Review / Avoid**) and a separately-labeled *detection confidence*, which is never conflated with a safety score.
- Every recommendation and every hazard is **explainable**: a real list of reasons and warnings, not a single computed boolean.
- Anything the app cannot determine — table sturdiness, wall type, anchoring, LiDAR availability — routes to an explicit `unknown` / `needsVerification` state. It is never silently upgraded to "confirmed."
- Geometric thresholds (window clearance, height-aware tipping reach) are centralized in one file and documented as **conservative internal heuristics**, not official standards — because no cited authority publishes a universal numeric clearance distance. Hazard volumes already include their clearance, so a margin is never applied twice.
- Every verification question is phrased so **"Yes" is the safer answer**, and "Not Sure" is never upgraded to "Yes".
- **AR overlays and markers only appear after relocalization.** RoomPlan reports geometry in its AR session's coordinates, so the scan's `ARWorldMap` is saved with the room; a fresh AR session must relocalize against it before anything is shown or placed.
- If no protection candidate survives filtering, the app says so — *"No recommended protection location could be identified from this scan"* — and falls back to Drop, Cover, Hold On. It never renders a synthetic green zone to avoid an empty state.

Behavioral guidance follows established Drop/Cover/Hold On (Çök/Kapan/Tutun) practice from AFAD, FEMA, the American Red Cross, and the Earthquake Country Alliance — see the in-app Sources screen for details and caveats.

## Privacy

- All camera, LiDAR, and AR processing happens on-device.
- Room scans, dimensions, and photos are never uploaded — there is no server to upload them to. A scan keeps one photo of the room (and a small floor texture) on the device for its 3D model; the camera keyframes used to read colors are discarded once the scan is saved.
- No account system, no analytics SDK, no ad SDK, no tracking.
- The app's own code contains zero networking calls (`grep -r "URLSession"` returns nothing). The one network use is the SafeZone Pro purchase, made through StoreKit and the RevenueCat SDK. RevenueCat receives an anonymous app user ID and the purchase, never a room, a scan, a dimension, or a photo.
- Ships a `PrivacyInfo.xcprivacy` manifest declaring no tracking and no collected data (only the required-reason entry for `UserDefaults`). RevenueCat's own manifest declares Purchase History, used for app functionality, not linked to the user, and not used for tracking. Xcode merges both into the privacy report.

## Tech Stack

| Layer | Frameworks |
|---|---|
| UI | SwiftUI with a small design system (warm canvas, rounded cards, ink pill buttons, safety-orange accents), Liquid Glass dock and panels, zoom navigation transitions, `@Observable` |
| Room appearance | Camera keyframes from the RoomPlan session, projective color sampling with depth/occlusion checks, CIE Lab k-means, procedural RealityKit furniture |
| Room understanding | RoomPlan (`RoomCaptureSession`, `RoomCaptureView`) |
| Spatial tracking & reconstruction | ARKit (scene reconstruction, world maps, raycasting) |
| Rendering | RealityKit (`ARView` holographic overlays; `RealityView` for the 3D room, the simulator, and the photo comparison) |
| Persistence | SwiftData (local-only, no CloudKit sync) |
| Haptics | Core Haptics |
| Concurrency | Swift structured concurrency, `@MainActor` by default (Swift 6 approachable concurrency) |
| Experimental scanner | Bundled Core ML detector (D-FINE on Objects365, int8, 19 MB) via Vision on ARKit's LiDAR mesh, depth, and planes (`Services/SpatialScan`); Debug builds only, off by default |

One third-party dependency: [RevenueCat](https://github.com/RevenueCat/purchases-ios-spm) (`purchases-ios-spm`, 5.x), used only for the SafeZone Pro purchase.

## Freemium (SafeZone Pro)

SafeZone AR has no ads. Its one purchase is **SafeZone Pro**, a one-time, non-consumable unlock (`safezone_pro_lifetime`, US $9.99) with Family Sharing turned on.

| Always free, every room | Free for one room | SafeZone Pro |
|---|---|---|
| Earthquake Mode, Siri and the Action button, the drill, the guides | Earthquake simulator, fix-it plan, PDF report | The simulator, fix-it plan, and PDF report for every room |
| Scan, verify, safety map, floor plan, AR overlay | (the first room the user chooses to simulate) | Shared with the user's Apple family |
| The simulator on the demo rooms | A second room is earned by finishing a drill and 3 fixes | |

- **One gate.** Every way into the simulator for a scanned room goes through `quakeLabAccess(_:onOpen:)` (`Features/Pro/QuakeLabAccessGate.swift`). The fix-it plan and the PDF report come from a simulation, so they need no gate of their own. The rules live in `ProAccessPolicy` (`Services/Purchases/ProAccess.swift`) and are unit-tested in `ProAccessTests`.
- **Free rooms** are stored per device in `UserDefaults` (`ProRoomSlots`). Deleting a room frees its slot, and a slot whose room no longer exists (for example after the store had to be replaced) is freed at launch.
- **Purchases** go through `ProStore` (RevenueCat): entitlement `life_triangle_pro`, the `default` offering's `$rc_lifetime` package. Debug builds use RevenueCat's Test Store, so the purchase can be tried in the Simulator. Launch with `-revenueCatAppStore` to use the App Store sandbox instead, or with `-proUnlocked` to act as if Pro were bought (for screenshots). Release builds use the App Store.
- **The Pro screen** (`ProPaywallView`) opens from Settings → SafeZone Pro (with Restore Purchases), or when a locked room's earthquake test is opened. It is never shown in Earthquake Mode, the drill, onboarding, or the guides.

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
├── App/                 Root view, typed router, app state, quick action, Earthquake Mode App Intent
├── Models/               SwiftData models + plain geometry/domain value types
├── Safety/               SafetyAssessmentEngine, HazardAssessmentEngine, spatial math, heuristics
├── Services/              RoomScanManager, ARSessionManager, RoomPersistenceService, CompatibilityChecker,
│                          haptics, flashlight, logging, SafeZone Pro purchases (Purchases/)
├── AR/                   RealityKit renderers, AR views, world relocalization
├── RoomModel/            Furniture layout and orientation, color analysis, and the RealityKit room builder
├── Features/              One folder per area: Onboarding, Home, Scan, Review, Verification,
│                          SafetyMap (results, floor plan, AR), Learn, Preparedness, Emergency, Settings, Pro
├── Components/            Design system, shared SwiftUI building blocks, and theme
└── Resources/             String catalogs for the app, Info.plist, and Siri phrases (English + Turkish)
```

## Requirements

| | |
|---|---|
| **Full spatial scanning** | iPhone/iPad with a LiDAR scanner (iPhone 12 Pro or later Pro models, recent iPad Pro) |
| **Limited Safety Mode** | Any iOS device running iOS 18+ — checklist, drill, and manual hazard marking still work |
| **Xcode** | 26 or later |
| **iOS deployment target** | 18.0 (Liquid Glass on iOS 26+, frosted materials on iOS 18–25) |

RoomPlan and AR world tracking require physical hardware — the Simulator can compile and run the UI, but cannot perform a real scan or relocalize an `ARWorldMap`. In Debug builds, **Settings → Developer → Add Sample Room** (or the `-sampleRoom YES` launch argument) inserts a synthetic room so the review, verification, and results flow can be exercised in the Simulator.

## Getting Started

```bash
git clone https://github.com/osmandemiroz/life-triangle.git
cd life-triangle
open life-triangle.xcodeproj
```

Select a physical, LiDAR-capable device as the run destination and build. No API keys, no `.env` file, no configuration step — the app has nothing to configure.

## Testing

Unit tests (Swift Testing) cover the Safety and Hazard engines (pure, `nonisolated` logic), floor-plan projection math, SwiftData persistence against an in-memory store, checklist seeding, navigation rules, and model content such as SF Symbol names:

```bash
xcodebuild test \
  -project life-triangle.xcodeproj \
  -scheme life-triangle \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:life-triangleTests
```

The room-model tests check that every furniture part stays inside its measured box for every archetype and shape hint, that pieces face the right way, that colors come only from pixels that really show a surface (depth and occlusion), that the YCbCr frame conversion keeps its orientation, and that the photo-vs-model camera lines up with the photo.

UI tests (XCTest) walk the first-run path — onboarding → home → Earthquake Mode — plus the guides and, in Debug, the sample-room results flow. Each launch uses an in-memory store and reset preferences:

```bash
xcodebuild test \
  -project life-triangle.xcodeproj \
  -scheme life-triangle \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:life-triangleUITests \
  -parallel-testing-enabled NO
```

## Continuous Integration

Every push and pull request to `main` runs through [`.github/workflows/ci.yml`](.github/workflows/ci.yml) on a macOS GitHub Actions runner:

1. Resolves the latest stable Xcode and an available iPhone simulator on the runner.
2. Builds the app in both **Debug** and **Release** configurations for iOS Simulator.
3. Runs the full `life-triangleTests` suite against the Debug build and uploads the `.xcresult` bundle as an artifact.

No signing, certificates, or secrets are required — the pipeline builds and tests against the Simulator only. Archiving and TestFlight/App Store delivery are intentionally not automated yet, since that requires provisioning this repository with real Apple Developer signing credentials.

Coverage includes the full decision matrix a safety engine like this needs: a sturdy confirmed table is recommended, the same table next to a window or an unanchored cabinet is downgraded or rejected, a glass table is never accepted as verified cover, stairs and doorways are never auto-recommended, heavy objects hanging above a spot disqualify it regardless of height, low-confidence detections are never silently treated as confirmed, an interior wall with a window at one end still offers its clear part, and a room with no viable candidate returns an explicit warning rather than a fabricated zone.

## Localization

Fully localized in **English** and **Turkish** via String Catalogs — every in-app string (`Localizable.xcstrings`), the Home Screen name and camera permission prompt (`InfoPlist.xcstrings`), and the Siri phrases (`AppShortcuts.xcstrings`) — including the core behavioral guidance in both languages:

| English | Turkish |
|---|---|
| Drop · Cover · Hold On | Çök · Kapan · Tutun |
| Recommended Protection Zone | Önerilen Korunma Alanı |
| Not a Structural Assessment | Yapısal Değerlendirme Değildir |

## Status

Release candidate. Core scanning, the safety engine, the floor plan, AR rendering, and the full navigation flow are implemented, build cleanly in Debug and Release, and pass the unit and UI test suites. The app declares its display name, export compliance (`ITSAppUsesNonExemptEncryption = NO`), and privacy manifest.

Still to do before submission: validate on-device LiDAR scanning, world-map capture at the end of a scan, and AR relocalization against physical hardware; then prepare App Store screenshots and metadata.

## Disclaimer

SafeZone AR is a preparedness aid. It evaluates visible room geometry and objects but cannot assess a building's structural integrity or predict how a building will behave during an earthquake. It is not endorsed by AFAD, FEMA, the American Red Cross, or the Earthquake Country Alliance. Follow instructions from local emergency authorities.
