# Testing Report

## 1. Automated Headless Validation (`res://tests/run_validation.gd`)
- **Result**: `SCENE_VALIDATION_PASS` (Exit Code `0`, zero failures)
- **Open-World Network**: `30398.31 m` (**30.40 km** total connected network: `4033.07 m` main corridor, `6576.11 m` core network + `9` expansion routes including city, industrial, agricultural, mountain & service loops)
- **Road Collision Sampling**: `126` main samples + `78` auxiliary samples + `739` expansion samples (**943/943** raycasts hit valid tarmac collision)
- **33-Vehicle Catalog (`PHASE7_CATALOG_PASS`)**: All 33 vehicles (including Commercial City Bus, Cargo Truck, and Delivery Van) verified for chassis collision, 4 physics wheels, 5 camera anchors, animated steering wheel & speedometer/RPM/fuel/pedal nodes, paint override, forward/reverse/ignition torque gating, and calibrated dry/wet/progressive/handbrake braking profiles (`sports_coupe72`, `suv90`, `everyday_evsedan24`, `breeze_hatch_gl`, `thar_trail_4x4`, `stratos_v10`, `city_bus_commercial`).
- **Lifecycle Stress Test (`PHASE1_SWITCH_AND_PAUSE_PASS`)**: `52` consecutive vehicle switches verified with exactly `1` `TrafficManager`, `1` `MainMenu`, `1` `CameraRig`, `1` `VehicleController`, `4` wheels, and `1` chassis collision node; pause/unpause state verified.
- **UI/UX, Economy, Physics Upgrades & Persistence v4 (`PHASE10_UI_ECONOMY_PERSISTENCE_PASS`)**: Verified Showroom search/filter tabs, Sandbox -> Career purchase/repair flow (`vehicle_health`/`tire_wear`/`brake_wear`), weight-reduction `RigidBody3D.mass` physics scaling, custom caliper/tint/license plate application, keyboard remapping + default reset, and full `AppMain` restart state restoration from `SaveManager` v4.
- **Advanced Simulation, 11 Modes, Environment & Photo Mode (`ADVANCED_SIM_MODES_PHOTO_PASS`)**: Verified all 11 gameplay modes (with Free Roam always free of mandatory objectives), 24h cycle (`10.0h` day / `22.5h` night), Thunderstorm smooth weather transition, Cruise Control / Speed Limiter / Hazard Lights, all 7 Camera Modes, Photo Mode FOV & pause flow, and Metric/Imperial simulation option propagation.
- **Corrupted Save Recovery (`PHASE1_SAVE_RECOVERY_PASS`)**: Verified invalid JSON primary save recovers automatically from `.bak.json`.
- **Traffic Verification (`PHASE4_TRAFFIC_PASS`)**: `20` pooled 3D agents with collision hulls, left-hand lane discipline, and `4` intersection signals verified.
- **Gameplay Verification (`PHASE8_GAMEPLAY_PASS`)**: Offline Dijkstra road-graph pathfinding (`34` path nodes), highlighted route polylines, full-screen POI map + exploration discovery tracking, proximity refueling/garage entry, and Free Roam / Time Trial mode transitions verified.

## 2. Standalone Windows Release Verification (`build/APEX-HORIZON.exe`)
- Executed exported `APEX-HORIZON.exe` directly on Windows 11 + NVIDIA GeForce GTX 1650 (`Vulkan 1.4.325 Forward+`) with `--benchmark`.
- **Exit Code**: `0` (clean startup, `1141.8 ms` scene load, all 4 rendering profiles completed without errors).

## 3. Graphical Visual Verification (`screenshots/`)
All 10 required gameplay/UI screenshots were captured directly on GTX 1650 and inspected (`01_main_menu.png` through `10_rain.png`).
