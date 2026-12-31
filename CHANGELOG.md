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
- **Phase 9 & 10**: Benchmarked exported `build/APEX-HORIZON.exe` on GTX 1650 (`55.1 FPS` avg at Medium 1080p), captured & verified 10 screenshots in `screenshots/`, updated documentation & pushed release.
