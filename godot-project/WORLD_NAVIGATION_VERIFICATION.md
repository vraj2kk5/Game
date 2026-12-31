# Connected road network and district pass

## Changes
- AStar3D road graph uses sampled spline segments, exact curve endpoints, and height-checked endpoint or explicitly declared junction connections. No proximity merging of unrelated parallel roads or different-height crossings.
- Route endpoints project onto the nearest road segment within 65 metres. Unreachable routes display an explicit message rather than a direct line across terrain. ETA uses routed distance and a bounded speed estimate; lane-specific guidance and actual traffic delays are not simulated.
- City Plaza and Industrial Cargo Yard now have two deterministic road access spurs, with widened, collision-enabled parking surfaces and GPS targets within their paved areas. The previously decorative roundabout obstructions were removed; these are ordinary connector junctions, not roundabouts.
- Expansion loops have edge markings and district signs. Existing tree, palm, and grass meshes are distributed in region-specific, visibility-managed chunks outside sampled road corridors. This is visibility culling, not memory streaming.
- Terrain surface interpolation uses the same triangle split as the terrain mesh. District-sign/vegetation anchors use terrain surface height, and the main road skirt outer edge meets that surface.
- Existing navigation and discovery API preserved; previous roundabout discovery keys migrate to connector names.

## Automated results (Godot 4.8 Linux, headless)
- `res://tests/run_road_network_validation.gd`: 67 checks, 0 failures. Synthetic road connectivity and elevation separation, actual deterministic map route connections, both parking access routes and collision rays, sign creation, interpolation against physics terrain, HUD unreachable-route handling, chunk creation.
- `res://tests/run_powertrain_validation.gd`: 21 checks passed.
- `res://tests/run_powertrain_integration.gd`: 26 checks passed.
- `res://tests/run_cockpit_validation.gd`: 33 checks passed.

The road test uses the real world-builder logic and collision geometry, but overrides materials and supplies primitive stand-in meshes for vegetation. The powertrain/cockpit fixture uses the pilot hatchback asset and substitutes other unavailable binary assets. These are not full-project graphical verification, and do not establish frame rate, visual realism or compatibility on Godot 4.5/GTX 1650. Full graphical launch, all-asset import, full-scene regression, screenshots and Windows export remain outstanding. Additional same-level interior intersections beyond those explicitly declared are not automatically routed. Existing fuel/EV service areas and highway median/merge geometry still need a dedicated access and lane-topology pass.
