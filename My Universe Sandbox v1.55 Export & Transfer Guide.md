# Project Export: My Universe Sandbox v1.55

## 1. Project Overview
- **Title:** My Universe Sandbox v1.55 — Photorealistic Astrophysics Simulator
- **Architecture:** Single-file interactive web application (`index.html`) built with HTML5 Canvas, Tailwind CSS, Web Audio API, and Firebase Firestore / BroadcastChannel real-time multiplayer sync.
- **Core Goal:** A multiplayer 2.5D/3D astrophysics sandbox where players create, edit, collide, heat/cool, and supervise realistic celestial bodies across cosmic timescales.

---

## 2. Complete Feature Specification (Versions v1.0 – v1.55)

### A. Navigation, Camera & Visual Scale
- **Pan & Zoom:** Drag empty space to pan vision; scroll or pinch to zoom continuously from **`0.00001x` to `1000x`**.
- **Trajectory Tracking:** Double-click / double-tap any celestial body to lock camera vision onto its trajectory and open the 3-screen supervising monitor.
- **1:1 True Scale Mode (`📏 1:1 True Scale`):** Toggles exact linear astrophysical sizes and orbital distances (`1 AU = 149,597,870 km`, Sun `109×` Earth, Jupiter `11.2×` Earth) alongside a live true-scale comparison ruler.
- **Circumstellar Habitable Zones (`🌱 Habitable Zones`):** Dynamically renders liquid-water habitable rings around all light-emitting stars, brown dwarfs, and accretion disks using the Stefan-Boltzmann luminosity law ($L \propto R^2 T^4$).

### B. Bipolar Time-Warp Engine
- **Range:** **`-30,000 yrs/sec`** (full reverse time) through **`0.00 sec/second` (Paused)** and **`1.00 sec/second` (Real-Time)** up to **`+300,000 yrs/second`**.
- **Precision Controls:** Includes an extended slider with a dedicated fine-seconds zone, unit selector (`Auto`, `sec/second`, `min/second`, `hrs/second`, `days/second`, `yrs/second`), and 1-click step buttons (`-1s`, `0s`, `1s`, `+1s`, `1m`, `1h`, `1d`, `-30kyr`, `+300kyr`).

### C. 5,250,000+ Virtualized Celestial Inventory & Persistent Spawn Brush
- **Catalog:** 5,250,000+ deterministic celestial objects across **Stars**, **Black Holes**, **Planets**, **Gas Giants**, **Exoplanets**, **Brown Dwarfs**, and **Moons & Small Bodies** (including real astronomical designations like `Sagittarius A*`, `TON 618`, `Stephenson 2-18`, `Kepler-186f`, `Gaia DR3`, `TOI`, `HD`, `GJ`, `WASP`, `Titan`, and `Halley's Comet`).
- **Persistent Multi-Spawn Brush:** Selecting any object keeps it active so you can tap/click space repeatedly to place multiple copies until you click **Done ✕** or switch tools.
- **Slingshot Launch & Gravity-Curved Trajectory:** Dragging an object in the opposite direction launches it, displaying a live dashed trajectory curve bent by the Newtonian gravity of nearby massive bodies.

### D. 3-Screen Supervising Monitor (Opens on Double-Tap / Double-Click)
1. **Screen 1: Situation (Unchangeable Read-Only Telemetry)**
   - **1:1 Real-Life Size Comparison Canvas:** Interactive zoomable comparison (`0.25x–250x`) against *Solar System Lineup*, *Mt. Everest*, *Continental USA*, *Moon*, *Mars*, *Earth*, *Jupiter*, *Sun*, *Betelgeuse*, and *Stephenson 2-18*, with volume equivalents.
   - **Live Readouts:** Diameter/width, mass, density ($\text{g/cm}^3$ & $\text{g/cm}^2$), surface gravity, travel/orbital speed, age in gigaseconds ($\text{Gs}$) and $\text{Gyr}$, length of year (orbit), length of day (rotation), min/avg/max temperature, atmospheric pressure, water depth, ozone layer (Dobson Units), similarity to original (%), life likelihood index (%), and atmospheric gas composition chart.
   - **Unit Switcher:** Convert measurements live between Metric SI (`km / kg / K / atm`), Earth-relative ($R_\oplus / M_\oplus / ^\circ\text{C}$), Gas-Giant scale ($R_J / M_J / \text{bar}$), and Stellar/Solar ($R_\odot / M_\odot / ^\circ\text{F}$).
2. **Screen 2: Interior & Full 118-Element Periodic Table Editor**
   - Live radial core-to-crust cross-section canvas with structural layer boundary radii in $\text{km}$.
   - Interactive **118-Element Periodic Table** (`#1 Hydrogen` to `#118 Oganesson`) with search filter, clickable element tiles, quick core presets (*H/He Star*, *C/O/Ne Giant*, *Si/Fe Core*, *Fe/Si/O Planet*, *Au/Pt/U Core*), and auto-rebalancing percentage sliders.
3. **Screen 3: Supervise & Edit Everything**
   - Edit **Name**, **Classification/Subtitle**, **Surface & Atmosphere Glow Colors**, **Polar Jets**, **Comet Tail**, or **Transform** into any celestial class.
   - **Orbital Controls:** Make the object revolve around any other body, adjust orbital/travel speed ($\text{km/s}$), spawn orbiting **Moons**, or enable/customize **Planetary Rings** (span & tint color).
   - **Physical & Climate Sliders:** Modify **Diameter/Width**, **Mass Multiplier**, **Age in Gigaseconds (Gs)**, **Average Temperature**, **Min/Max Temp Spread**, **Atmospheric Pressure**, **Water Depth**, **Ozone Layer**, **Day Length (hours)**, **Atmosphere O₂/N₂/CO₂ Balance**, **Material Composition**, **Similarity (%)**, and **Life Likelihood (%)**.
   - **Trash Can:** Scroll to the bottom of Screen 3 and click **🗑️ Trash → Proceed** to erase an object.

### E. Photorealistic Planets, Space Laser, Collisions & Audio
- **Photorealistic Procedural Textures:** Offscreen spherical maps with rotating continents, coastal shelves, polar ice caps, cyclonic clouds, Jupiter's turbulent belts & Great Red Spot, Saturn's golden bands, Mars's canyons, lunar craters, and solar photosphere granulation + 3D day/night terminator shadows.
- **High-Energy Space Laser & Time-Dilation Thermal Effects:** Customize beam color, intensity, and aperture width. Firing at a planet boils oceans into rising steam particles, glows with magma fissures ($>750\text{ K}$), freezes ($<140\text{ K}$), and cools gradually based on the active time-dilation speed.
- **Realistic Collisions & Accretion:** Colliding bodies trigger shockwaves, debris particles, and realistic cube-root radius & mass growth ($R_{\text{new}} = \sqrt[3]{R_1^3 + R_2^3}$) for the surviving body.
- **Space Jazz & Astrophysics SFX:** Built-in Web Audio synthesized Space Jazz loop (`🎷 Jazz & SFX`) plus realistic sound effects for collisions, heating/steam, cooling/freezing, spawning, and UI clicks.

### F. 40-Step Animated Tutorial, Settings & Multiplayer
- **40-Step Visual Animation Tutorial:** Purely animated interactive canvas walkthrough; tap anywhere to advance step-by-step or skip.
- **First-Click Flight Notes:** Helpful quick-tips card displayed the first time a player clicks a celestial body.
- **Top-Right Settings & Multiplayer:** Includes **Reset Universe** (*Solar System* / *Empty Deep Space*), global unit presets, audio toggles, and a **Multiplayer Room Code** (`UNIV-42`) syncing state across tabs and cloud sessions.
- **Watchdog Recovery:** Automatic error detection and stabilization banner.

---

## 3. Copy-Paste Prompt for Starting a New Session

> "Build or continue **My Universe Sandbox v1.55** as a single-file HTML5/Canvas/Tailwind web application. Include:
> 1. Photorealistic procedural celestial bodies (continents, clouds, craters, Jovian bands, solar granulation, day/night terminators) and 1:1 real-life scale comparison (Earth, Jupiter 11×, Sun 109×).
> 2. Bipolar time-warp slider from `-30,000 yrs/sec` to `+300,000 yrs/second` with fine second-by-second controls (`-1s`, `0s`, `1s`, `+1s`, `1m`, `1h`, `1d`).
> 3. Virtualized inventory of `5,250,000+` celestial objects with persistent multi-spawn brush, slingshot launch, and gravity-curved trajectory preview.
> 4. Double-click/double-tap camera trajectory following and a 3-Screen Supervising Monitor: Screen 1 (read-only telemetry + zoomable 1:1 size comparison), Screen 2 (radial interior cutaway + full 118-element periodic table editor), and Screen 3 (edit every property, rings, moons, orbit parent, age in gigaseconds, width, temperature, materials, and bottom Trash Can erase).
> 5. Space laser with customizable color, intensity, and width causing ocean boiling, magma glow, and time-dilation-coupled cooling; realistic collision explosions with cube-root mass/size growth; circumstellar habitable zones; Web Audio Space Jazz & SFX; a 40-step animated visual tutorial; top-right Settings with Reset & Multiplayer Room Code; and `0.00001x` to `1000x` zoom."