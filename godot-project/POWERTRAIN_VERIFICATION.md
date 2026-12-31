# Prompt 7 — powertrain foundation and regression tests

Base: `d4dc5810bf3343dbe3e7721a6bb7aae4c3c836cc`.

## Implemented
- Single aerodynamic drag calculation using each vehicle's drag coefficient and frontal area; rolling resistance is contact-dependent.
- Consistent torque and RPM calculations from wheel radius, gear, final drive, efficiency and driven-wheel count; gear-specific coast braking and progressive RPM limiter using uncapped shaft speed.
- Shift torque interruption, reverse-specific RPM, EV single reduction ratio in both directions, manual clutch free-rev and optional stationary stall in the Simulation (legacy HARDCORE) profile.
- Independent per-wheel traction reduction and ABS pressure modulation using Godot's skid saturation proxy; rear handbrake assignment resets every tick. ESC intervention also requires lateral slip.
- Configurable off-boost torque and turbo spool for selected turbo/diesel catalog entries. Other vehicles preserve their stock torque curves.
- Four profiles: Arcade, Balanced (old profile ID 1), Simulation (old ID 2), Realistic (new ID 3). Existing save numeric IDs remain intact.
- Empty fuel/battery cuts drive torque when ownership simulation is enabled; zero charge survives save/load. Approximate consumption now responds to delivered wheel torque, including reverse. The existing generic fuel-unit scale is retained for gameplay compatibility.

## Verified locally (Godot 4.8, Linux/headless)
- `tests/run_powertrain_validation.gd`: 16 checks passed, exit 0.
- `tests/run_powertrain_integration.gd`: 24 checks passed, exit 0. Uses a synthetic four-wheel fixture and flat collision track. Recorded 10.899 m/s after two seconds of acceleration and 0.050 m/s after two seconds of service braking; these are fixture numbers, not catalog-car benchmarks.
- Controller and MainMenu script check-only compilation passed in a text-source snapshot with temporary stand-ins for unavailable GLB imports. These stand-ins are not committed.

## Run on the real project (Godot 4.5 target)
From the project directory, use the console executable:
```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/run_powertrain_validation.gd
godot --headless --path . --script res://tests/run_powertrain_integration.gd
godot --headless --path . --script res://tests/run_validation.gd
```
Use the installed Godot 4.5 console binary path if it is not in PATH.

## Not yet validated or implemented
- No claim of full-scene, actual imported vehicle, Windows/GTX 1650, or Godot 4.5 runtime validation. The complete binary assets were unavailable in this environment.
- Run the existing road and fleet braking benchmarks before accepting the new physics calibration. ABS uses skidinfo, not an instrumented physical wheel-slip ratio.
- Full clutch torque transfer, CVT, hybrid power splits, differential locks, advanced tire/load/temperature model, hill-start, aquaplaning and blended service-brake EV regeneration are still pending. Current coast braking is an approximation.
- No Windows build has been exported; the existing executable remains unchanged.

## Follow-up (Prompt 7 / Prompt 8)
- Adds approximate EV coast-energy recovery bounded by motor work, charge power, efficiency and battery headroom. EV draw now uses driven-wheel mechanical work and accessory load; the four fictional EV definitions have explicit illustrative battery sizes and charge-power limits.
- Latest standalone regression: 21 math checks and 26 controller fixture checks passed on Godot 4.8. These include stationary/full-battery recovery limits and actual net battery recovery during synthetic flat-track coasting.
- Service-brake blended regeneration, hybrid splitting, detailed tire temperature/load, CVT, differential locks and full 4.5 Windows fleet calibration remain pending.
