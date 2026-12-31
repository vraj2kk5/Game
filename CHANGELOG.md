# Changelog

## [godot-realism-overhaul] - Major Overhaul & Release Build
- **Phase 1**: Unified `AppMain` vehicle switching lifecycle, fixed `TrafficManager`/`MainMenu`/`CameraRig`/wheel duplication, added gamepad bindings & atomic backup save recovery (`52` switch stress test passing).
- **Phase 2**: Generated 7 CC0 Blender 4.5 Indian environment GLBs (`indian_petrol_station`, `indian_ev_hub`, `indian_highway_gantry`, `indian_dhaba_building`, `indian_tree_canopy`, `indian_palm_tree`, `grass_tuft`), corridor-graded terrain, continuous slope-aligned medians/guardrails, expressway tunnel, viaduct piers & night streetlights.
- **Phase 3**: Centered live `SubViewport` rear-view mirror inside windshield bezel, animated fuel & temperature dials, wipers (`P`), opening doors (`K`), emissive GLB lights, chrome mirrors, and layered procedural audio.
- **Phase 4**: Replaced BoxMesh traffic with 3D Blender Indian traffic fleet (`autorickshaw`, `city_bus`, `cargo_truck`, `motorcycle`, sedans, SUVs) using physics collision hulls, left-hand following gaps, overtaking & intersection signals.
- **Phase 5**: Added `ShowroomStage.gd` interactive 3D studio turntable inside `MainMenu.gd` with functional engine/brake/grip/suspension/drivetrain/cosmetic garage upgrades and graphics presets.
- **Phase 6**: Expanded connected open-world road network to `26.27 km` (`26268.73 m`) with 6 themed loops, POIs & chunk/LOD visibility culling.
- **Phase 7**: Expanded `VehicleRegistry` to `33` distinct vehicles across all 10 classes (including Commercial Van, Truck & Bus) using 30 Blender 4.5 GLBs + `.tres` resources with brake discs, calipers, openable hood/trunk/doors, RPM/fuel/pedal animations, surface-dependent physics (`ASPHALT`/`GRAVEL`/`GRASS`), ABS/TCS/ESC assists, spatial `AudioStreamPlayer3D`, tire skid/gravel sound layers & master volume control.
- **Phase 8**: Added offline `NavigationMap.gd` live minimap, pan/zoom full map, POI routing, proximity refueling (`F`), and Free Roam / Highway Cruise / Time Trial / Parking Challenge modes.
- **Phase 9 & 10**: Benchmarked exported `build/APEX-HORIZON.exe` on GTX 1650 (`55.1 FPS` avg at Medium 1080p), captured & verified screenshots in `screenshots/`, updated documentation & pushed release.
- **UI/UX, Ownership & Upgrades Overhaul**:
  - Redesigned `MainMenu.gd` into an immersive full-screen native game overlay over live 3D `ShowroomStage` turntable (Continue Driving, New Game, Free Roam, Showroom, My Garage, Upgrades, World Map, Settings, Exit Game).
  - Upgraded `Showroom` with live search, category & spec sorting (`Top Speed`, `Power`, `Torque`, `Weight`, `Price`), 10-field spec sheet, side-by-side active car comparison, paint preview & `Engine Sound` rev preview.
  - Added `My Garage` fleet list with wear/damage bars (`vehicle_health`, `tire_wear`, `brake_wear`, `fuel_level`), Repair/Service, Refuel, and Sell actions.
  - Expanded physics & visual upgrades in `VehicleController.gd`: ECU stages, Turbocharger packages, Weight reduction (`RigidBody3D.mass`), Tire compounds (`Street`, `SemiSlick`, `OffRoad`), Wheel styles, Brake caliper colors, Window tint & Custom license plate + Before/After comparison.
  - Added `SaveManager` v4 schema (`credits`, `owned_vehicles`, `sandbox_mode`, `sim_options`, `best_times`), live controller status & persistent keyboard remapping (`InputManager.gd`).
- **Advanced Open-World Simulation, Missions, Environment & Photo Mode (`GameModeManager.gd`, `CameraRig.gd`, `HUD.gd`, `WorldBuilder.gd`)**:
  - Added 11 gameplay modes (`Unlimited Free Roam`, `Highway Driving`, `City Driving`, `Time Trial`, `Parking Challenge`, `Precision Driving`, `Fuel Economy Challenge`, `Delivery Mission`, `Taxi Mission`, `Long-Distance Road Trip`, `Custom Session`) with 3D world beacons & GPS routing.
  - Added continuous 24-hour day/night sun & sky cycle, smooth weather transitions, thunderstorm lightning flashes, night building porch lighting, and night emissive traffic headlights/taillights.
  - Added cruise control (`U`), speed limiter (`Z`, `+/-`), hazard lights (`X`), parking brake (`J`), optional mechanical collision damage, mouse analog steering, input sensitivity, and independent `ABS`/`TCS`/`ESC` toggles.
  - Upgraded HUD with speed limit zone badge, digital RPM/fuel bars, warning indicators, windshield rain droplet + wiper clearing overlay, minimal/hidden HUD (`H`), and Metric/Imperial unit selection.
  - Expanded camera system to 7 modes (`Chase`, `Cockpit`, `Hood`, `Bumper`, `Rear`, `Cinematic`, `Free`) plus full interactive **Photo Mode (`F4`)** with free-fly movement, FOV, exposure, time-of-day, weather adjustments, and clean PNG capture.
