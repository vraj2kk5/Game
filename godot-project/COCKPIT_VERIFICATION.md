# Prompt 8 cockpit and vehicle geometry milestone

## Implemented
- The original GitHub catalog hatchback GLB was downloaded and checked: its named front axle was at positive Z and rear axle at negative Z, opposite the Godot driving frame. Shared `VehicleGeometry` detects reversed imports by named axle positions, rotates only when required, and corrects the camera lateral position. The showroom uses the same correction.
- Camera anchors now live on the vehicle body rather than the imported model. Native VehicleWheel3D suspension, steering and spin are used directly. Removed the additional visual suspension offset and duplicate manual spin/steer animation.
- Live rear monitor uses the same world, excludes the player render layer to avoid self-occlusion/feedback, and stops rendering outside cockpit view. Its placement remains an approximate virtual rear view, not an exact optical reflection.
- High/low beams (F7), cabin light (F6), and five wiper settings (P: auto/off/intermittent/low/high) are functional, with their keybindings and HUD status integrated. F remains the station interaction key.
- The original Breeze City Hatch pilot has a regenerated GLB: curved body shell, actual wheel arch cutouts, swept/tapered greenhouse, rounded steering rim, more detailed seats, dashboard controls, instrument dials and a named infotainment screen. Its corrected camera eye position is stored in its resource. The screen shows actual speed, gear and charge/fuel level, and clears with ignition off.
- Generator now takes explicit vehicle IDs and a portable project path; it does not overwrite existing tuning definitions unless explicitly requested.

## Validation
- Godot 4.8 Linux/headless: `tests/run_cockpit_validation.gd` passed 33 checks with the actual newly generated hatchback asset, not a substitute mesh. Prior tests of the original GitHub hatchback passed 30 checks before the display checks were introduced.
- Synthetic flat-track hatchback reached 28.32 km/h after two seconds of acceleration; not a full-world or measured real-car benchmark.
- Godot 4.8 headless check-only compilation passed for VehicleController, ShowroomStage and AppMain.
- `run_powertrain_validation.gd`: 21 checks passed; `run_powertrain_integration.gd`: 26 checks passed.
- The pilot GLB was generated with Blender 4.3.2. Studio previews inspected during refinement showed better cabin and wheel geometry but a visibly stylized, low-detail car. They are Blender asset previews, not the game's graphical capture on a GTX 1650.

## Reproduce
From the repository root:
```powershell
blender -b --python tools/generate_vehicle_catalog.py -- --project godot-project --only breeze_hatch_gl
```
If Blender/Godot are not on PATH, use the installed executable paths. Import the project, then run:
```powershell
godot --headless --path godot-project --import
godot --headless --path godot-project --script res://tests/run_powertrain_validation.gd
godot --headless --path godot-project --script res://tests/run_powertrain_integration.gd
godot --headless --path godot-project --script res://tests/run_cockpit_validation.gd
godot --headless --path godot-project --script res://tests/run_validation.gd
```

## Pending
Actual full-game frame captures and mirror rendering on Windows/Godot 4.5, full fleet audit, true side mirrors, higher-fidelity cockpit meshes and UV/PBR materials, interactive mouse-operated controls, navigation screen integration and final GPU profiling. Only the pilot car has new authored geometry; the other 32 vehicles retain their existing assets.
The pilot does not have a separate animated hood panel: removed an overlapping placeholder panel in favor of the uninterrupted curved shell.
No existing Windows executable/PCK has been rebuilt or modified. No photorealism or release-readiness claim.
