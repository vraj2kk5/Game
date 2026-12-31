# Visual and Runtime Verification

## Current implementation checks
- Generated spline length: 4,024.79 m.
- Road, highway, junction, and heightfield meshes have collision shapes; ray queries hit both the road and terrain.
- All three CC0 vehicle definitions load with four GLB-anchored physics wheels, steering-wheel and speed-needle nodes, camera anchors, customizable paint slots, and non-empty torque curves.
- Headless physics drive test: all four wheels contacted the road after reset; peak speed was 17.39 m/s after four seconds of throttle, then decreased from 17.39 to 14.61 m/s during one second of braking.
- PBR checks confirm asphalt and terrain color/normal/roughness/AO maps are assigned. Day/night environments, HDRI, and a reflection probe are present in the generated scene.
- Godot 4.5 headless scene validation passes; the 300-frame main-scene run starts without script/runtime errors.
- Asset validation passes for 37 local assets, including GLB structure, CC0 metadata, named wheel/steering/interior nodes, and paint materials.

These are structural and physics results, not a graphical performance benchmark. The drive test runs in Godot's headless physics runtime and does not measure rendering, FPS, frame time, GPU memory, or utilization. Procedural audio playback is deliberately not started by the headless test runner.

## Gameplay screenshots
The existing [third-person image](screenshots/third_person.png) and [cockpit image](screenshots/cockpit.png) are from the previous blockout and are not evidence for the new route or materials. No new GUI gameplay screenshots have been captured or reviewed; the local UI capture request returned no image, so the eight-view visual gate remains open.

## Visual quality limitations
- The three generated CC0 vehicles include cabin geometry, but OEM-level fidelity has not been established.
- The cockpit, paint, glass, tire, and interior materials have not passed visual review.
- The newly generated settlement/vegetation, night lighting, HDRI reflections, and highway have not been inspected in a fresh gameplay capture.
- Compatibility rendering remains configured, but Compatibility, Mobile, and Forward+ have not been benchmarked against each other.

## Performance status
The available system reports Windows 11 Home, an AMD Ryzen 7 4800H, NVIDIA GeForce GTX 1650 (4 GiB reported adapter memory), and AMD integrated graphics, matching the requested CPU/GPU target. No graphical FPS/frame-time, draw-call, GPU-memory, utilization, or scene-loading benchmark has been recorded. Target-device performance remains unverified.

## Outstanding gate
Graphical gameplay screenshots and visual review are still required for exterior, cockpit, third-person driving, curved highway, urban, countryside, daytime, and nighttime views. Actual rendered performance and audible gameplay audio also remain unverified; do not mark the visual quality gate complete until those checks are performed.
