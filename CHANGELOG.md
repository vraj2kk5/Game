# Changelog

## Unreleased — Godot realism branch
- Corrected forward and reverse drivetrain force directions relative to the vehicle's route heading.
- Added physics checks that catch reverse-direction acceleration and verify the vehicle brakes before changing between forward and reverse.
- Revalidated the 4 km route, 300-frame headless scene run, and 37 local assets.

## 2026-12-31 — Phase 8-9 verification pass
- Restored Vitest jsdom/localStorage test infrastructure.
- Added 13 vehicles for a 30-vehicle catalog.
- Added optional GLB vehicle asset loading with procedural fallback.
- Added Electron/electron-builder dependencies.
- Verified production build, tests, dev server, portable executable, and NSIS installer.
