# Performance Report

## Historical Web/Electron build results
- Automated production build: passing.
- Bundle: 718.75 KB JavaScript, 6.12 KB CSS.
- Development server: HTTP 200 at `http://127.0.0.1:5173`.
- Windows packaging: completed successfully.

These figures describe the legacy web application, not the active Godot project. They have not been re-run; the separate historical testing report records a different JavaScript bundle size, so neither value is presented as a current verified result.

## Godot 4.5 status
- Test host: Windows 11 Home, AMD Ryzen 7 4800H, NVIDIA GeForce GTX 1650 (4 GiB reported adapter memory), with AMD integrated graphics also present.
- The headless driving regression reached a 21.32 m/s peak speed; this is a physics result, not a rendering-performance measurement.
- Debug builds expose an F3 overlay for in-session average/minimum observed FPS, average/worst frame time, draw calls, and renderer-reported video memory. The overlay was not measurable in this headless-only validation run.
- No graphical 1080p FPS, frame time, draw calls, GPU memory, CPU/GPU utilization, or scene-loading benchmark has been recorded.
- Compatibility, Mobile, and Forward+ have not been benchmarked against one another. Target-device performance remains unverified.
