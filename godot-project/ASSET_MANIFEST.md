# Asset Manifest

| Asset | Local location | Source | Creator | License | Attribution |
|---|---|---|---|---|---|
| Sports GLB (uncompressed) | `assets/vehicles/sports_uncompressed.glb` | https://github.com/mrdoob/three.js/blob/dev/examples/models/gltf/ferrari.glb | three.js authors | MIT | Include the three.js MIT copyright notice |
| Everyday GLB | `assets/vehicles/everyday.glb` | https://github.com/zuujis-cc0/free-game-assets-cars | Zuujis / original asset authors | CC0 1.0 | Attribution not required |
| SUV GLB | `assets/vehicles/suv.glb` | https://github.com/zuujis-cc0/free-game-assets-cars | Zuujis / original asset authors | CC0 1.0 | Attribution not required |
| Kenney road GLBs | `assets/environment/road-*.glb` | https://kenney.nl/assets/city-kit-roads | Kenney | CC0 1.0 | Attribution not required |
| Kenney building GLBs | `assets/environment/building-*.glb` | https://kenney.nl/assets/city-kit-suburban | Kenney | CC0 1.0 | Attribution not required |
| Kenney streetlight GLB | `assets/environment/streetlight.glb` | https://kenney.nl/assets/city-kit-roads | Kenney | CC0 1.0 | Attribution not required |
| Kenney tree GLB | `assets/environment/tree.glb` | https://kenney.nl/assets/city-kit-suburban | Kenney | CC0 1.0 | Attribution not required |
| Asphalt PBR maps (color, normal GL, roughness, displacement) | `assets/materials/asphalt/` | https://ambientcg.com/view?id=Asphalt013 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Forest ground PBR maps (color, normal GL, roughness, AO, displacement) | `assets/materials/terrain/` | https://ambientcg.com/view?id=Ground037 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Rock PBR maps (color, normal GL, roughness, AO, displacement) | `assets/materials/rock/` | https://ambientcg.com/view?id=Rock030 | ambientCG | CC0 1.0 / Public Domain | Attribution not required |
| Daylight HDRI | `assets/environment/kloppenheim_06_puresky_1k.hdr` | https://polyhaven.com/a/kloppenheim_06_puresky | Poly Haven | CC0 1.0 | Attribution not required |

The original Three.js procedural project remains in the repository and on `legacy-threejs-phase-8-9`.

The Godot road, terrain, and daylight sky load these local maps. Vehicle paint/interior materials and detailed production-ready vehicle/interior geometry are not yet supplied by these assets.

## Integrity
Run `python tools/asset_pipeline.py` to validate local file types and produce `tools/asset_validation.json`.
