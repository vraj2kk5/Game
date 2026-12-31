# Visual and Runtime Verification

## Current implementation checks
- Generated spline length: 4,024.79 m.
- Road, highway, junction, and heightfield meshes have collision shapes; ray queries hit both the road and terrain.
- Headless physics drive test: peak speed 21.07 m/s after four seconds of throttle; speed decreased from 21.07 to 15.80 m/s during one second of braking; wheel contact was confirmed.
- PBR checks confirm asphalt and terrain color/normal/roughness/AO maps are assigned. Day/night environments, HDRI, and a reflection probe are present in the generated scene.
- Godot headless world validation passes. A 300-frame main-scene run exits without script/runtime errors, but Godot prints an ObjectDB-leak warning at forced shutdown.

These are structural and physics results, not a graphical performance benchmark. The drive test runs in Godot's headless physics runtime; it does not measure rendering, FPS, frame time, GPU memory, or utilization.

## Gameplay screenshots
The existing [third-person image](screenshots/third_person.png) and [cockpit image](screenshots/cockpit.png) are from the previous blockout and are not evidence for the new route or materials. No new GUI gameplay screenshots have been captured or reviewed; the eight-view visual gate remains open.

## Visual quality limitations
- The imported sports car and Kenney environment models are still low-detail. A high-quality licensed vehicle with a detailed, matching interior has not been acquired or integrated.
- The cockpit, paint, glass, tire, and interior materials have not passed visual review.
- The newly generated settlement/vegetation, night lighting, HDRI reflections, and highway have not been inspected in a fresh gameplay capture.
- Compatibility rendering remains configured, but Compatibility, Mobile, and Forward+ have not been benchmarked against each other.

## Performance status
The available system reports an AMD Ryzen 7 4800H and NVIDIA GeForce GTX 1650 (with AMD integrated graphics). No FPS/frame-time, draw-call, GPU-memory, utilization, or scene-loading benchmark has been recorded on the graphical game. Target-device performance therefore remains unverified.
