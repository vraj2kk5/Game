# APEX HORIZON — Godot Driving Prototype

## Native engine
This branch uses Godot 4.5 and the Compatibility rendering backend. The Godot scene generates a roughly 4 km Curve3D/Path3D route, two road junctions, a divided multi-lane section, a noise-based heightfield with matching collision, local ambientCG PBR ground/asphalt/rock textures, and a Poly Haven daylight HDRI. The legacy screenshots are from an earlier blockout and do not demonstrate this updated scene.

## Launch
1. Install Godot 4.5.
2. Import `project.godot`.
3. Run the main scene.

Controls:
- `W`: accelerate
- `S`: brake
- `R`: reverse
- `A/D`: steer
- `C`: cockpit/third-person camera toggle
- `Backspace`: reset to the route
- `L`: headlights; `Q/E`: indicators
- `N/B`: shift up/down; `T`: toggle automatic/manual transmission
- `Y`: toggle day/night

## Validation
Run the structural/runtime checks with:

```powershell
& 'C:\Godot4\Godot_v4.5-stable_win64_console.exe' --headless --path . --script res://tests/run_validation.gd
python tools\asset_pipeline.py
```

The current licensed car models remain low-detail; no finished high-quality cockpit, vehicle-specific interior, measured renderer comparison, or target-device performance report is claimed. The Compatibility renderer and existing sports GLB still require visual and driving review in the actual game window.
