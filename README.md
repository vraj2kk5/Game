# APEX HORIZON

Native **Godot 4.5 (Forward+ Vulkan)** open-world driving simulator built around a **26.27 km** connected Indian-inspired road network, **30 distinct vehicles**, animated cockpit instrumentation, left-hand AI 3D traffic with signals, offline GPS navigation & minimap, interactive 3D showroom/garage, and persistent `user://` save recovery.

## Implemented Features
- **30 Distinct Vehicles**: 3 high-detail CC0 vehicles (`sports_coupe72`, `suv90`, `everyday_evsedan24`) + 27 Blender 4.5 generated original vehicles across Hatchbacks, Sedans, Compact SUVs, Off-Road 4x4s, Pickups, Sports Coupes, Luxury Saloons, Hybrids, and Supercars/Hyper-EVs.
- **26.27 km Connected Open-World Road Network**:
  - 4.03 km main spline corridor + 2.54 km side-road loop (`Intersection_1100`, `Intersection_2920`, `SideRoadConnector`) + 19.69 km across 6 expansion highways/passes (`WesternCityLoop`, `MountainHairpinPass`, `IndustrialCargoLoop`, `VillageCountrysideRing`, `CoastalOuterBypass`, `HighlandForestCircuit`).
  - Graded terrain corridors with sloped embankments, concrete Jersey medians, expressway tunnel & viaduct bridge piers, green overhead NH gantries, Indian Petrol Station, EV Fast-Charge Hub, Dhabas, settlements, streetlights, and organic MultiMesh canopy/palm/grass foliage.
- **Vehicle & Cockpit Realism**:
  - Centered live `SubViewport` rear-view mirror, chrome exterior mirrors, animated steering wheel, speedometer/fuel/temperature dials, windshield wipers (`P`), opening doors (`K`), emissive GLB headlamps/brake/reverse/turn lenses, ABS/TCS/ESC driving profiles (`ARCADE`, `SIMULATION`, `HARDCORE`), and layered procedural `AudioStreamGenerator` engine/turbo/EV/wind/wet-road synthesis.
- **Intelligent Left-Hand 3D Traffic**:
  - `AnimatableBody3D` physics collision hulls (`TrafficManager`) using Blender 3D Auto-Rickshaws, City Buses, Cargo Trucks, Motorcycles, Sedans & SUVs with lane keeping, safe following distances, expressway overtaking, player avoidance, and 24-second red/amber/green intersection signals.
- **Native PC UI, 3D Showroom & Garage (`Esc`)**:
  - Live `ShowroomStage` 360° turntable studio with camera presets (`3/4`, `Front`, `Rear`, `Side`, `Cockpit`), door inspection, paint swatches/finishes, alloy wheel & upholstery tints, functional physics upgrades (Power, Brakes, Grip, Suspension Stiffness, Ride Height, Final Drive, Steering Sensitivity, Exhaust) with before/after comparison, and per-vehicle persistence via `SaveManager` + automatic backup recovery.
- **Offline GPS Navigation, Modes & Weather (`M`, `Y`, `O`, `F`)**:
  - Bottom-right live GPS minimap, pan/zoom full-screen map with clickable POIs & custom pins, turn-by-turn ETA banner, proximity refueling/charging (`F`), Time Trial / Free Roam / Highway Cruise / Parking Challenge modes, Time of Day (`Sunrise`–`Night`), and Weather (`Clear`–`Heavy Rain` / `Fog`).

## Build & Validation
- **Portable Windows Release**: `build/APEX-HORIZON.exe` + `build/APEX-HORIZON.pck` (tested standalone on Windows 11 + NVIDIA GeForce GTX 1650, `1141.8 ms` scene load, `55.1 FPS` avg at Medium 1080p).
- **Headless Validation**:
  ```powershell
  C:\Godot4\Godot_v4.5-stable_win64_console.exe --headless --path godot-project --script res://tests/run_validation.gd
  ```
- **Visual Captures**: See `screenshots/` (`01_main_menu.png` through `10_rain.png`).
