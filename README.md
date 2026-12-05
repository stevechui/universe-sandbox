# My Universe Sandbox v1.55 — iOS

Native iPhone/iPad port of the web app described in
`My Universe Sandbox v1.55 Export & Transfer Guide.md`, built with SwiftUI + Metal.

## Build & run
1. Open `UniverseSandbox.xcodeproj` in Xcode 27+ (first build may prompt for the Metal Toolchain:
   `xcodebuild -downloadComponent MetalToolchain`).
2. Select the **UniverseSandbox** scheme and an iPhone or iPad simulator/device, then Run.
   For a real device, set your Team under *Signing & Capabilities* and change the bundle id
   (`com.universesandbox.app`) to one you own.

3. **Mac:** the same target runs natively on macOS 14+ via Mac Catalyst. Pick **My Mac** as the run
   destination and Run. Trackpad: pinch or scroll to zoom, click-drag to pan, double-click to track a body.

Physics/catalog unit tests: `cd Packages/UniverseCore && swift test`

## Layout
| Path | What |
|---|---|
| `Packages/UniverseCore` | Pure-Swift engine: bodies, leapfrog N-body + Kepler (extreme warp), collisions, thermal, 5.25M virtual catalog, 118-element table, units, time-warp mapping, save snapshots |
| `UniverseSandbox/Rendering` | Metal renderer: procedural sphere-impostor planets/stars/black holes, rings, jets, tails, particles, starfield |
| `UniverseSandbox/Input` | MTKView + gestures (pan, pinch, scroll-zoom, tap, double-tap, slingshot, laser) |
| `UniverseSandbox/UI` | HUD, time-warp bar, inventory, 3-screen monitor, settings, laser controls, 40-step tutorial |
| `UniverseSandbox/Audio` | AVAudioEngine synth: Space Jazz loop + SFX |

## Debug launch arguments (Debug builds only)
`-demoSelect Earth -demoScreen 0|1|2 -demoZoom 300 -demoWarp 3600 -demoHeat 900 -demoHZ YES -demoInventory YES -demoSettings YES`

## Not yet implemented
- Multiplayer sync (room code `UNIV-42` is shown; `SyncService` protocol in UniverseCore is the seam).
