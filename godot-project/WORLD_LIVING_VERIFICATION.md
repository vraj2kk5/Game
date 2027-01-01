# Service roads and living-world traffic

## Service roads
- Three deterministic 74m access spurs off the expressway service bypass connect to the road network. Terminal forecourts have physical road collision, wider marked bays and GPS destinations independent of model centers.
- Garage, fuel and EV facilities are outside the driveable bay, above a concrete foundation, with simplified static obstacle footprints. These are parking/interaction areas, not modeled drive-through workshops. Service interactions require being in the 7m bay radius and stopped; legacy fixture/custom POIs retain the former default radius.
- Road/terrain-aware prop placement excludes most overlapping settlement buildings and vegetation from access roads and sites. The three services remain discoverable by their existing names.
- Total generated centerline road network: approximately 30.74 km (including the prior roads).

## District traffic
- Five suitable districts populated with ten additional traffic vehicles, preserving the original 20-vehicle main-road pool. Density and distance culling apply separately, retaining the performance budget.
- Conservative, sampled conflict-free corridor selection avoids nearby roads, junction mouths and approaches. Vehicles keep left, slow for turns, yield to parked/moving player vehicles, light their brakes, and recycle only off-screen. A stationary leader causes a complete stop rather than endless creeping.
- Not a junction-routing AI: district agents stop at corridor boundaries if visible and recycle when both ends are outside the activation radius. They do not turn across intersections or travel between districts yet.

## Verification
Godot 4.8 Linux with actual project assets:
- Service access: 50 checks passed, including connected GPS, road/apron physics rays, service proximity and facility collisions.
- District traffic: 20 checks passed, including actual map corridor clearance, both directions, player following, no visible teleport and collision activation.
- Original main-road traffic: 21 checks passed.
- Full-scene regression with the service-access changes: SCENE_VALIDATION_PASS (exit 0), including 33 vehicles, 52 switches and save recovery. District-specific tests ran after the district-traffic change.
- No graphical inspection on the GTX 1650 or new Windows export. Facility collision is simplified, and route lengths are generated centerline distances rather than real geographic locations.
