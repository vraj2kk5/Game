# Service roads and living-world traffic

## Service roads
- Three deterministic 74m access spurs off the expressway service bypass connect to the road network. Terminal forecourts have physical road collision, wider marked bays and GPS destinations independent of model centers.
- Garage, fuel and EV facilities are outside the driveable bay, above a concrete foundation, with simplified static obstacle footprints. These are parking/interaction areas, not modeled drive-through workshops. Service interactions require being in the 7m bay radius and stopped; legacy fixture/custom POIs retain the former default radius.
- Road/terrain-aware prop placement excludes most overlapping settlement buildings and vegetation from access roads and sites. The three services remain discoverable by their existing names.
- Total generated centerline road network: approximately 30.74 km (including the prior roads).

## District traffic
- Five suitable districts populated with ten additional traffic vehicles, preserving the original 20-vehicle main-road pool. Density and distance culling apply separately, retaining the performance budget.
- Conservative, sampled conflict-free corridor selection avoids nearby roads, junction mouths and approaches. Vehicles keep left, slow for turns, yield to parked/moving player vehicles, light their brakes, and recycle only off-screen. A stationary leader causes a complete stop rather than endless creeping.
- Not a junction-routing AI: district agents stop at corridor boundaries if visible and recycle when both ends are outside the activation radius. They do not turn across intersections or travel between districts yet.

## Verification
Godot 4.8 Linux with actual project assets:
- Service access: 50 checks passed, including connected GPS, road/apron physics rays, service proximity and facility collisions.
- District traffic: 20 checks passed, including actual map corridor clearance, both directions, player following, no visible teleport and collision activation.
- Original main-road traffic: 21 checks passed.
- Full-scene regression with the service-access changes: SCENE_VALIDATION_PASS (exit 0), including 33 vehicles, 52 switches and save recovery. District-specific tests ran after the district-traffic change.
- No graphical inspection on the GTX 1650 or new Windows export. Facility collision is simplified, and route lengths are generated centerline distances rather than real geographic locations.

## Chassis impact and damage
- Uses actual mass-normalized chassis contact impulses from the physics tick, not render-frame speed loss. Horizontal contact face normals and local contact points distinguish front, rear, left and right; ordinary road support and impacts below 2.2 m/s are ignored. A 0.22s cooldown suppresses repeated reports of the same crash.
- Front damage reduces power and cooling efficiency; front/rear damage reduces brake force; side damage reduces the corresponding wheel grip and adds a bounded steering pull. Effects are tunable gameplay approximations, not crash engineering models.
- Persistent per-car damage zones use existing customization/save data. Older saves load with undamaged zones and retain their previous scalar health. Repair clears localized damage, restoring handling without refueling. The full HUD shows affected zones on a dedicated warning row; the minimal HUD hides it.
- Supported articulated panels (hood, trunk and doors) get small damage-dependent hinge offsets. This is not a soft-body or deformable-mesh implementation; static models cannot show this panel effect.
- Damage validation: 31/31 checks passed. Includes real front and side collisions using the imported Breeze Hatch, ordinary ground settling, resting contact, power/brake/grip effects, HUD warning visibility, save round-trip, damage/ownership toggles, repair and old-save compatibility.
- Final focused regression: 301/301 checks across powertrain math (21), powertrain integration (26), cockpit (33), audio (14), road network (66), services (18), main-road traffic (21), service access (50), district traffic (20) and damage (31).
- Combined-world/vehicle full-scene regression: SCENE_VALIDATION_PASS (exit 0). Verified all 33 catalog vehicles, seven braking profiles, 52 switches, 129-node connected navigation, economy/persistence, 11 modes, seven cameras, environmental controls and save recovery. The dedicated damage suite independently verifies the revised HUD warning row.

## Mission progression and release preparation
- Highway, city, time trial, precision and economy drives now require ordered GPS gates. Flying past a delivery or taxi pickup does not advance its objective; a continuous two-second stationary dwell is required. Cargo pickup uses the Industrial Cargo Yard and parking uses the real service apron.
- Completion count, reward total, latest duration/summary and time-trial personal best are saved locally. The mode menu displays the total and per-mode tooltips. Free roam stays unlimited; resets and vehicle switching cancel active missions rather than allowing accidental completion.
- Economy challenge counts gross EV energy from vehicle-specific battery capacity (kWh) and modeled ICE fuel (litres, nominal 65 L tank). Budgets are gameplay targets rather than real-world efficiency ratings. District, service, mountain and expressway speed limits are selected using the closest road.
- Mission validation: 32 checks passed on Godot 4.8 using the real generated world, road graph and vehicle. The fixture tests mission state transitions and GPS; it does not constitute a human-driven full route.
- Added a single-command release builder with isolated test saves, package smoke-launch, SHA-256 manifest, and a matching Godot 4.5 Windows CI workflow. Headless GPU benchmark requests now fail instead of claiming meaningful FPS.

## Junction traffic and adaptive graphics
- District route endpoints now smoothly blend to the main road's grade; main-road guardrails leave openings at junctions instead of visually spanning the approaches.
- Two of the existing 10 district vehicles follow continuous lane-center paths (Western City and Village Countryside), entering from and returning to the main road in opposite directions. The selected paths are sampled and conformed to actual road collision before activation, with unsupported paths rejected. The other district vehicles retain bounded corridors. All pools combined remain capped at 30 vehicles.
- Through vehicles stop at a holding point until the main-road merge gap clears; nearby main-road agents include merging vehicles in their following/lane-clear snapshots. Through vehicles also follow the player and other cars, with offscreen-only recycling. This is limited to two validated shallow merges, not a general intersection or city-wide destination planner.
- Network traffic validation: 20/20 checks passed with the full generated collision world. Existing district/service and road-network tests also pass after grade blending.
- Optional adaptive resolution lowers only 3D scaling in 5% increments after sustained slow frames; it raises scale after a longer stable recovery, never above the selected preset or below 70%. Default is off. Rehydrated graphics controls preserve saved traffic, volume, FOV, ownership and quality values.
- Graphics validation: 16/16 checks passed, including governor hysteresis and UI state preservation. Actual GTX 1650 FPS and visible quality remain unmeasured.
- Pause now freezes mission time, vehicle wear/energy/odometer updates and world weather. Mission validation increased to 34/34 checks. Diagnostics ignore prior saves and suppress save writes; requesting a headless benchmark exits with status 2 and leaves a seeded save unchanged.
- Benchmark now reports resolution and GPU identity, compares three quality presets at the same expressway location, and samples an additional city cockpit and heavy-rain night cockpit. These are static rendered workload samples, not a human-driven benchmark.
- The preceding Windows CI checkpoint successfully built a matching Godot 4.5 executable and pack, ran source tests and launched the native headless executable. These later changes require a fresh workflow run.
