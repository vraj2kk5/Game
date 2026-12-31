# Visual and Runtime Verification

## Current implementation checks
- Generated main spline length: 4,033.07 m; connected road network length: 6,576.11 m.
- Road, highway, junction, and heightfield meshes have collision shapes. Headless ray checks hit road collision at 126 main-route and 78 auxiliary-route samples, including both connector junctions. A vehicle accelerated on the side-road connector to 4.35 m/s with all four wheels in contact; this is a short physics check, not a full-length graphical drive.
- All three CC0 vehicle definitions load with four GLB-anchored physics wheels, steering-wheel and speed-needle nodes, camera anchors, clearcoat-enabled customizable paint slots, and non-empty torque curves.
- Headless physics drive test: peak speed was 20.92 m/s; full braking reduced it to 13.64 m/s over one second. Vehicle-specific 100–0 km/h stops measured 50.61 m/3.93 s (sports coupe), 50.78 m/3.93 s (SUV), and 51.02 m/3.93 s (EV). Dry 60–0 km/h stops were 19.18–19.24 m; reduced-grip wet stops were 27.60–27.75 m. Progressive 100–0 stops measured 57.10–57.23 m. Rear-wheel handbraking reduced speed by 6.11–7.68 m/s in 1.5 s. These are headless physics measurements, not graphical results.
- The service-brake force-to-mass settings are approximately 27.5 per 1,000 kg, matching Godot 4.5's documented 25–30 range for hard braking.
- The brake regression checks confirm the body-level brake value reaches all wheels, the handbrake affects only the rear wheels, and drivetrain torque remains interlocked during direction changes.
- Godot's `VehicleBody3D.brake` setter propagates its value to every `VehicleWheel3D`; the previous `brake = 0` assignment erased the individual wheel values. The controller now sets body-level service braking first, then adds the handbrake only to rear wheels.
- F12 debug capture and `--capture-screenshots` now read the rendered viewport after `RenderingServer.frame_post_draw` and save PNGs to `user://diagnostics`. This capture path has not yet been exercised in a graphical session.
- PBR checks confirm asphalt and terrain color/normal/roughness/AO maps are assigned. Day/night environments, HDRI, and a reflection probe are present in the generated scene.
- Godot 4.5 headless scene validation passes; the 300-frame main-scene run starts without script/runtime errors.
- Asset validation passes for 37 local assets, including GLB structure, CC0 metadata, named wheel/steering/interior nodes, and paint materials.

These are structural and physics results, not a graphical performance benchmark. The drive test runs in Godot's headless physics runtime and does not measure rendering, FPS, frame time, GPU memory, or utilization. Procedural audio playback is deliberately not started by the headless test runner.

## Gameplay screenshots
The existing [third-person image](screenshots/third_person.png) and [cockpit image](screenshots/cockpit.png) are from the previous blockout and are not evidence for the new route or materials. No new GUI gameplay screenshots have been captured or reviewed; the local UI capture request returned no image, so the visual gate remains open.

For manual capture, open `godot-project/project.godot` in Godot 4.5 and run the project with F5. Drive with W/A/D; C cycles cameras, V switches vehicles, Y toggles day/night, O toggles wet roads, and Backspace resets the vehicle. Press F12 after each view is on screen; the output path is printed in the Godot console and images are saved under the project's `user://diagnostics` directory.

## Visual quality limitations
- The three generated CC0 vehicles include cabin geometry, but OEM-level fidelity has not been established.
- The cockpit, paint, glass, tire, and interior materials have not passed visual review.
- The newly generated settlement/vegetation, night lighting, HDRI reflections, and highway have not been inspected in a fresh gameplay capture.
- Compatibility rendering remains configured, but Compatibility, Mobile, and Forward+ have not been benchmarked against each other.

## Performance status
The available system reports Windows 11 Home, an AMD Ryzen 7 4800H, NVIDIA GeForce GTX 1650 (4 GiB reported adapter memory), and AMD integrated graphics, matching the requested CPU/GPU target. No graphical FPS/frame-time, draw-call, GPU-memory, utilization, or scene-loading benchmark has been recorded. Target-device performance remains unverified.

## Outstanding gate
Graphical gameplay screenshots and visual review are still required for exterior, cockpit, third-person driving, curved highway, urban, countryside, daytime, and nighttime views. Actual rendered performance and audible gameplay audio also remain unverified; do not mark the visual quality gate complete until those checks are performed.
