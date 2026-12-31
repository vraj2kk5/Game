# Changelog

## Unreleased — Godot realism branch
- Corrected forward and reverse drivetrain force directions relative to the vehicle's route heading.
- Added physics checks that catch reverse-direction acceleration and verify the vehicle brakes before changing between forward and reverse.
- Revalidated the 4 km route, 300-frame headless scene run, and 37 local assets.
- Fixed service braking being overwritten by `VehicleBody3D.brake = 0`; calibrated dry braking per vehicle and added wet-grip, progressive-braking, and rear-only handbrake behavior.
- Added visible wet-road material/grip toggle and F12/debug-command screenshot capture after rendered frames, saved under `user://diagnostics`.
- Configured a clearcoat layer on the licensed vehicle models' customizable paint surfaces while preserving their imported PBR materials.
- Added an F3 debug overlay for live performance sampling without claiming unmeasured graphical results.
- Connected the two side-road junctions with a spline frontage loop and densified route elevations after collision sampling found sections buried beneath the heightfield.

## 2026-12-31 — Phase 8-9 verification pass
- Restored Vitest jsdom/localStorage test infrastructure.
- Added 13 vehicles for a 30-vehicle catalog.
- Added optional GLB vehicle asset loading with procedural fallback.
- Added Electron/electron-builder dependencies.
- Verified production build, tests, dev server, portable executable, and NSIS installer.
