# Asset Manifest

| Asset | Local location | Source | Creator | License | Attribution |
|---|---|---|---|---|---|
| Sports GLB (uncompressed) | `assets/vehicles/sports_uncompressed.glb` | https://github.com/mrdoob/three.js/blob/dev/examples/models/gltf/ferrari.glb | three.js authors | MIT | Include the three.js MIT copyright notice |
| Everyday GLB | `assets/vehicles/everyday.glb` | https://github.com/zuujis-cc0/free-game-assets-cars | Zuujis / original asset authors | CC0 1.0 | Attribution not required |
| SUV GLB | `assets/vehicles/suv.glb` | https://github.com/zuujis-cc0/free-game-assets-cars | Zuujis / original asset authors | CC0 1.0 | Attribution not required |
| Coupe72 vehicle with cabin | `assets/vehicles/coupe72_sports.glb` | https://github.com/mcfletch/blender-vehicles/tree/729850699941bc641c798d1437df8554d34609e1 | blender-vehicles contributors | CC0 1.0 (model) | Attribution not required |
| SUV90 vehicle with cabin | `assets/vehicles/suv90_cc0.glb` | https://github.com/mcfletch/blender-vehicles/tree/729850699941bc641c798d1437df8554d34609e1 | blender-vehicles contributors | CC0 1.0 (model) | Attribution not required |
| EV sedan24 vehicle with cabin | `assets/vehicles/evsedan24_everyday.glb` | https://github.com/mcfletch/blender-vehicles/tree/729850699941bc641c798d1437df8554d34609e1 | blender-vehicles contributors | CC0 1.0 (model) | Attribution not required |
| Vehicle grain/instrument texture maps | `assets/vehicles/*_grain.png`, `assets/vehicles/*_instruments.png` | https://github.com/mcfletch/blender-vehicles/tree/729850699941bc641c798d1437df8554d34609e1 | blender-vehicles contributors | CC0 1.0 (model exports) | Attribution not required |
| Kenney road GLBs | `assets/environment/road-*.glb` | https://kenney.nl/assets/city-kit-roads | Kenney | CC0 1.0 | Attribution not required |
| Kenney building GLBs | `assets/environment/building-*.glb` | https://kenney.nl/assets/city-kit-suburban | Kenney | CC0 1.0 | Attribution not required |
| Kenney streetlight GLB | `assets/environment/streetlight.glb` | https://kenney.nl/assets/city-kit-roads | Kenney | CC0 1.0 | Attribution not required |
| Kenney tree GLB | `assets/environment/tree.glb` | https://kenney.nl/assets/city-kit-suburban | Kenney | CC0 1.0 | Attribution not required |
| Asphalt PBR maps (color, normal GL, roughness, displacement) | `assets/materials/asphalt/` | https://ambientcg.com/view?id=Asphalt013 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Forest ground PBR maps (color, normal GL, roughness, AO, displacement) | `assets/materials/terrain/` | https://ambientcg.com/view?id=Ground037 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Rock PBR maps (color, normal GL, roughness, AO, displacement) | `assets/materials/rock/` | https://ambientcg.com/view?id=Rock030 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Daylight HDRI | `assets/environment/kloppenheim_06_puresky_1k.hdr` | https://polyhaven.com/a/kloppenheim_06_puresky | Poly Haven | CC0 1.0 | Attribution not required |
| Blender-generated Indian environment & landmark GLBs | `assets/environment/generated/*.glb` | Generated via `tools/generate_environment_props.py` (Blender 4.5) | APEX HORIZON Project | CC0 1.0 | Original project assets |
| Blender-generated Indian traffic vehicle GLBs | `assets/traffic/*.glb` | Generated via `tools/generate_traffic_vehicles.py` (Blender 4.5) | APEX HORIZON Project | CC0 1.0 | Original project assets |
| Blender-generated 27 catalog vehicle GLBs | `assets/vehicles/catalog/*.glb` | Generated via `tools/generate_vehicle_catalog.py` (Blender 4.5) | APEX HORIZON Project | CC0 1.0 | Original project assets |

The three generated vehicle models were built from the pinned `blender-vehicles` source revision. The source generator is GPL-licensed; only its separately CC0-licensed exported models are included here, and no generator scripts are distributed. The original Three.js procedural project remains in the repository and on `legacy-threejs-phase-8-9`.

The Godot road, terrain, and daylight sky load these local maps. The generated models include cabin geometry and interactive node metadata; that does not certify OEM-level visual accuracy or replace graphical review.

## Integrity
Run `python tools/asset_pipeline.py` to validate local file types and produce `tools/asset_validation.json`.
