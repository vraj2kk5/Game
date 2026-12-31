# Known Issues

## Godot 4.5 current branch
- The three local CC0 vehicles load and drive, but their generated models and cabin geometry have not passed a visual fidelity review and are not production-grade automotive assets.
- No fresh gameplay screenshots have been captured or reviewed; the existing screenshots show an earlier blockout.
- The F12 and debug-command screenshot capture path is implemented but still requires a graphical run to verify actual saved viewport images.
- Wet-road grip currently uses an explicit reduced-grip/brake-force approximation; it is not yet connected to rain particles, windshield effects, or environmental audio.
- Renderer comparisons, graphical FPS/frame-time, resource utilization, scene-loading time, and audible gameplay output remain unverified.
- The project's Compatibility renderer is configured, but Compatibility, Mobile, and Forward+ have not been benchmarked.

## Legacy web/Electron implementation
- The web vehicle meshes are procedural; optional GLB loading does not replace those meshes.
- The Electron app uses the default icon and Windows executables are unsigned because no signing certificate is configured.
