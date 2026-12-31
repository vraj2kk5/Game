# Testing Report — APEX HORIZON

## Godot 4.5 current-branch verification
- Godot editor scan: **PASS**.
- Structural and physics validation (`godot-project/tests/run_validation.gd`): **PASS**. The generated route measured 4,024.79 m; road and terrain collision/PBR checks, all three vehicle definitions, wheel contact, forward acceleration direction, braking, and both direction-change interlocks passed.
- Physics drive measurements: peak speed 21.32 m/s; braking reduced speed from 21.32 to 20.21 m/s over one second. These are headless physics measurements, not FPS or visual-quality results.
- Main-scene headless run (`--quit-after 300`): **PASS**.
- Local asset pipeline: **PASS**, 37 assets validated.
- Graphical gameplay screenshots, rendered performance, and in-game audio playback remain unverified; see [Godot visual verification](godot-project/VISUAL_VERIFICATION.md).

The following sections are historical results for the legacy web/Electron implementation. They are not Godot runtime results.

## 1. Automated Testing (`Vitest` — `npm test`)
All **10 automated tests** across 2 test suites passed (`tests/physics.test.ts` and `tests/catalog_save.test.ts`):
- **Vehicle Physics (`tests/physics.test.ts`)**:
  - Automatic transmission acceleration, gear upshifting with ECU rev-matching, and odometer integration: **PASS**
  - Surface & weather braking distance physics (dry `Asphalt` vs `Mud` + `HeavyRain`): **PASS**
  - Manual transmission shifting + Electric Vehicle instant torque curve (`volta-apex-plaid`): **PASS**
  - Fuel/EV battery consumption, collision damage accumulation, and repair reset: **PASS**
- **Vehicle Catalog & Save Persistence (`tests/catalog_save.test.ts`)**:
  - 17-vehicle registry across all 8 categories (`Hatchback`, `Sedan`, `SUV`, `Luxury`, `Sports`, `Supercar`, `Electric`, `Off-Road`): **PASS**
  - Performance upgrades (`ECU Stage 3`, `TwinTurbo`, `Weight Reduction`, `Race Transmission`) modifying actual horsepower, mass, and shift time: **PASS**
  - Runtime vehicle registration via `registerVehicle()` without modifying core architecture: **PASS**
  - `SaveManager.save()` / `SaveManager.load()` persistence: **PASS**
  - Corrupted primary save automatic recovery from backup (`apex_horizon_save_backup_v1`): **PASS**

## 2. Production Build Verification (`tsc && vite build`)
- `tsc` strict type-checking: **PASS** (0 errors)
- `vite build`: **PASS** (clean bundle in `dist/`, ~617 KB JS + 6 KB CSS)

## 3. Live Browser 3D & UI Verification (`http://127.0.0.1:5173`)
Verified via headless Chromium browser session:
- **Main Menu**: Rendered cleanly with 0 uncaught JS errors.
- **3D Canvas & Driving HUD**: Full-viewport WebGL2 canvas + minimap + speedometer, RPM bar, gear, fuel, damage, and indicator pills rendered properly.
- **Camera Switching & Interior**: `FirstPerson` camera rendered roof, A-pillars, hood, rear-view & side mirrors with live reflections, steering wheel, and dashboard display. (Post-test fix applied to raise `dashY` and `steeringWheel` above the lower body deck so the entire wheel and cluster are unobstructed.)
- **Driving & Physics**: Holding `W` accelerated smoothly with live speed/RPM updates and minimap movement.
- **Pause, Garage & World Map**: Verified Pause telemetry update, Garage customization tabs (`Exterior`, `Performance`, `Interior`, `Service`), and World Map with 12 POIs, GPS waypoint selection, and Fast Travel.

## 4. Manual Testing Remaining (On User's Windows 11 + GTX 1650 Laptop)
- Physical Xbox / PlayStation controller & steering wheel Force Feedback / vibration testing via Web Gamepad API.
- Audio playback verification on Windows 11 speakers/headphones (engine profiles, turbo blow-off, interior muffling, rain, horn).
- 1080p 30–60 FPS benchmark across `VeryLow`–`Ultra` presets on NVIDIA GTX 1650.
- Building the standalone Windows `.exe` via `npm run build:win` on Windows 11.
