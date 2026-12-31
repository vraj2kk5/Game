# APEX HORIZON — Godot Visual Slice

## Native engine
This branch uses Godot 4.5 with the Compatibility rendering backend, which was selected for predictable GTX 1650 support.

## Launch
1. Install Godot 4.5.
2. Import `project.godot`.
3. Run the main scene.

Controls:
- `W`: accelerate
- `S`: brake/reverse
- `A/D`: steer
- `C`: cockpit/third-person camera toggle

## First milestone
The current vertical slice is a paved 500 m route with a real GLB sports car, sidewalks, lane markings, streetlights, buildings and vegetation. The vehicle uses Godot `VehicleBody3D` and `VehicleWheel3D`.
