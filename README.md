# APEX HORIZON

Native Godot 4.5 (Forward+ Vulkan) open-road driving simulation featuring a 6.58 km connected Indian-inspired road network, three distinct vehicles, cockpit & chase cameras, left-hand AI traffic, dynamic weather/time-of-day, and persistent `user://` save recovery.

## Verified Features
- **Renderer**: Forward+ Vulkan (`1920x1080`), verified on NVIDIA GeForce GTX 1650.
- **Road Network**: 4.03 km main spline route + 2.55 km auxiliary/highway network (6.58 km total drivable).
- **Vehicles**: Sports Coupe (`sports_coupe72`), SUV (`suv90`), EV Sedan (`everyday_evsedan24`) with torque curves, 5-speed/EV drivetrains, `DrivingProfile` (`ARCADE`, `SIMULATION`, `HARDCORE`), aerodynamic drag, engine braking, and procedural `AudioStreamGenerator` audio.
- **Cameras**: 5 camera modes including chase camera, cockpit with mouse head-look, seat adjustment, interior `OmniLight3D`, and `SubViewport` rear-view mirror.
- **World & Traffic**: Pooled Indian left-hand `TrafficManager`, `MultiMeshInstance3D` roadside trees, Petrol Pump, EV Charging Station, `TimeOfDay` & `WeatherType` (`GPUParticles3D` rain).
- **UI & Persistence**: Native `MainMenu` (`Esc`), `HUD` modes (`H`, `F3` perf), `SaveManager` (`user://` with backup recovery).

## Build & Run
- **Godot Version**: Godot 4.5-stable (Standard Windows x86_64)
- **Portable Release**: `build/APEX-HORIZON.exe`
- **Headless Validation**:
  ```powershell
  C:\Godot4\Godot_v4.5-stable_win64_console.exe --headless --path godot-project --script res://tests/run_validation.gd
  ```
