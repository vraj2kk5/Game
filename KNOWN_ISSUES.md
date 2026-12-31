# Known Issues

- Audio uses real-time procedural `AudioStreamGenerator` synthesis rather than recorded multi-layer studio audio samples.
- `OS.get_static_memory_usage()` reports `0.0` in non-debug release exports (`ram_mib=0.0` in exported benchmark log; measured `137.4–138.5 MiB` static RAM in debug benchmark runs).
- Automated multi-minute validation, 52-switch stress runs, and standalone `.exe` benchmark runs were executed directly; an interactive 30-minute human free-roam session was not manually driven end-to-end.
- Rain streak droplets are fine high-velocity vertical particles optimized to avoid heavy overdraw on GTX 1650; heavy rain is most prominent visually in motion via wet asphalt specular reflections and reduced visibility fog.
