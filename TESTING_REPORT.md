# Testing Report

## Headless Validation (`res://tests/run_validation.gd`)
- **Status**: `SCENE_VALIDATION_PASS` (exit code 0)
- **Route Length**: `4033.07 m` main route, `6576.11 m` total drivable network
- **Collision Samples**: `126` main road, `78` auxiliary road
- **Braking Profiles**:
  - `sports_coupe72`: 100-0 `49.50 m` (`3.85 s`), 60-0 `19.07 m` (`2.37 s`), wet 60-0 `26.96 m`
  - `suv90`: 100-0 `50.31 m` (`3.88 s`), 60-0 `19.31 m` (`2.38 s`), wet 60-0 `27.25 m`
  - `everyday_evsedan24`: 100-0 `50.30 m` (`3.88 s`), 60-0 `19.17 m` (`2.37 s`), wet 60-0 `27.19 m`
- **Drive Test**: Max speed `20.74 m/s`, brake test `20.74 -> 13.24 m/s`, `WHEELS_IN_CONTACT: 4`

## Graphical Verification (`--capture-screenshots`)
- **GPU**: NVIDIA GeForce GTX 1650 (Vulkan 1.4.325, Forward+)
- **Result**: Exited with code 0, zero script errors.
- **Screenshots**:
  - `gameplay_third_person_3049919.png`
  - `gameplay_cockpit_3446958.png`
