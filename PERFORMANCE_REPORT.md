# Performance Report (Measured on Target Hardware)

- **Hardware**: Windows 11, AMD Ryzen 7, **NVIDIA GeForce GTX 1650 (4 GB VRAM)**
- **Resolution & Renderer**: **1920 × 1080**, Godot 4.5-stable **Forward+** (Vulkan 1.4.325)
- **Tested Binary**: Standalone exported Windows release (`build/APEX-HORIZON.exe`, `96.6 MB .exe` + `57.7 MB .pck`)
- **Scene Load Time**: `1141.8 ms` (**1.14 seconds** for full 26.27 km road network + 30-vehicle registry)

## Measured Exported Build Benchmark (`--benchmark`)
| Graphics Preset | Settings | Avg FPS | 1% Low FPS | Avg Frame Time | p99 Frame Time | Draw Calls | GPU VRAM |
|---|---|---:|---:|---:|---:|---:|---:|
| **Low 1080p** | Scale `0.80`, MSAA Off, SSAO Off | **59.6 FPS** | 54.1 FPS | 16.77 ms | 18.48 ms | 2919 | 637.0 MiB |
| **Medium 1080p (Default)** | Scale `0.90`, MSAA 2x, SSAO On | **55.1 FPS** | 48.9 FPS | 18.16 ms | 20.44 ms | 3252 | 720.4 MiB |
| **High 1080p** | Scale `1.00`, MSAA 4x, SSAO On | **47.9 FPS** | 43.8 FPS | 20.88 ms | 22.81 ms | 3138 | 823.9 MiB |
| **Night + Heavy Rain (Medium)** | Scale `0.90`, MSAA 2x, `2200` Rain + Night Lights | **56.9 FPS** | 49.3 FPS | 17.58 ms | 20.29 ms | 3254 | 720.8 MiB |

## Optimization Techniques Applied
- Hardware-culled `MultiMeshInstance3D` instancing (`visibility_range_end = 920m`) for foliage, median barriers, guardrails, and streetlights.
- Pooled `TrafficManager` (`20` pre-instantiated vehicles recycled & distance-culled outside `680m`) eliminating runtime instantiation stutters.
- Default preset tuned to **Medium 1080p** delivering **55.1 FPS** (`48.9` 1% low) well inside GTX 1650's 4 GB VRAM budget (`~720 MiB`).
