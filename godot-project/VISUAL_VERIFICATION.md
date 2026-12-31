# Visual Verification — Native Godot Vertical Slice

## Actual gameplay captures
- [Third-person capture](screenshots/third_person.png)
- [Cockpit capture](screenshots/cockpit.png)

## Captured review
- The third-person frame shows a real sports GLB, a continuous paved route, white lane markings, sidewalks and terrain.
- The cockpit frame now has a stable RHD eye position, dashboard and steering wheel; it no longer clips through the vehicle body.
- The environment currently has oversized/under-detailed building and vegetation placements; these are acceptable only as block-in assets, not as the final realistic world.
- The cockpit and exterior require higher-detail asset variants and proper PBR textures before the visual milestone can be declared complete.

## Verification status
- Godot 4.5: launched successfully with GTX 1650 Compatibility rendering.
- Headless runtime: 300-frame scene validation passed.
- Refactored scene: headless runtime passed after architecture refactor.
- Capture behavior: automatic cockpit switching removed; screenshots require `--capture-screenshots`.
- Legacy Three.js tests: 10/10 passing.
- Legacy production build: passing.
- Windows native export: blocked by export-template download size/time in this environment.
