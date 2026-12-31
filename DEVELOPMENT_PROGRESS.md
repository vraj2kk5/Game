# Development Progress

- **Milestone A (Foundation)**: Godot 4.5-stable installed, Forward+ Vulkan configured, 6.58 km road network & heightfield terrain verified.
- **Milestone B (Visual & Cockpit Overhaul)**:
  - Fixed road/terrain winding, chase camera snap, left-lane spawn, transparent glass, and `SubViewport` rear-view mirror (`820e83c`).
  - Added cockpit mouse head-look, seat position adjustment, interior `OmniLight3D`, and `RearMirrorGlass` (`bdb7d0b`).
  - Added natural grass terrain tint, `MultiMeshInstance3D` roadside trees, Petrol Pump & EV Charging Station (`d707e43`).
- **Milestone C (Physics, UI, Traffic, Weather, Save)**:
  - Added `DrivingProfile` (`ARCADE`, `SIMULATION`, `HARDCORE`), aerodynamic drag, engine braking (`a8bb8ff`).
  - Added native `MainMenu` (`Esc`) and `HUD` modes (`H`) (`3ab191c`).
  - Added garage `apply_garage_tuning` & `set_paint_finish` (`4c4dc45`).
  - Added pooled Indian left-hand `TrafficManager` (`e490be6`).
  - Added `TimeOfDay` & `WeatherType` with `GPUParticles3D` rain (`c68ee7c`).
  - Added `user://` `SaveManager` with backup recovery (`12bdf34`).
- **Final Audit & Release**:
  - Fixed `MainMenu.gd` `engine_redline_rpm` property access.
  - Re-verified `SCENE_VALIDATION_PASS` and graphical Forward+ screenshot capture on GTX 1650.
  - Exported `build/APEX-HORIZON.exe`.
