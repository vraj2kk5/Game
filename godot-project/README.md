# APEX HORIZON — Godot Driving Prototype

## Native engine
This branch uses Godot 4.5 and the Compatibility rendering backend. The Godot scene generates a 4.03 km Curve3D/Path3D main route with a connected side-road loop for 6.58 km total, a divided multi-lane section, and a noise-based heightfield with matching collision. The road and terrain use local ambientCG PBR textures and a Poly Haven daylight HDRI. The legacy screenshots are from an earlier blockout and do not demonstrate this updated scene.

## Launch
1. Install Godot 4.5.
2. Import `project.godot`.
3. Run the main scene.

Controls:
- `W`: accelerate
- `S`: brake
- `R`: reverse
- `A/D`: steer
- `C`: cycle chase, cockpit, bonnet, bumper, and rear cameras
- `V`: switch between the coupe, SUV, and EV sedan
- `Backspace`: reset to the route
- `L`: headlights; `Q/E`: indicators
- `N/B`: shift up/down; `T`: toggle automatic/manual transmission
- `Y`: toggle day/night
- `O`: toggle wet-road appearance and reduced tire/brake grip
- `F12` (debug builds): capture the rendered viewport after frame rendering completes; images are written under `user://diagnostics`
- `F3` (debug builds): toggle the live performance overlay; average/minimum observed FPS, frame time, draw calls, and renderer-reported video memory are measured since the last toggle

## Validation
Run the structural/runtime checks with:

```powershell
& 'C:\Godot4\Godot_v4.5-stable_win64_console.exe' --headless --editor --path . --quit
& 'C:\Godot4\Godot_v4.5-stable_win64_console.exe' --headless --path . --script res://tests/run_validation.gd
python tools\asset_pipeline.py
```

For a graphical debug capture, run from PowerShell without `--headless`:

```powershell
& 'C:\Godot4\Godot_v4.5-stable_win64.exe' --path 'C:\Users\Asus\Downloads\Game-main\Game-main\godot-project' -- --capture-screenshots
```

Three locally stored CC0 vehicle models include cabin geometry and vehicle-specific physics/camera data. Their visual quality, cockpit fidelity, and audible in-game output remain subject to graphical review; no renderer comparison or target-device performance result is claimed.
