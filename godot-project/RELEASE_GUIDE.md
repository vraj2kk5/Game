# APEX HORIZON release and verification

The current development branch is `codex/prompt-7-powertrain`. Historical files in the repository's `build/` directory use Godot 4.5 and predate the current vehicle physics, roads, traffic and missions. Do not pair them with a pack exported by a different engine version.

## Reproducible release

1. Install Python 3.11+ and the Godot 4.5-stable Windows console/editor plus **matching** official export templates. The original Windows release used 4.5; compatibility must be verified by the release run.
2. From the repository root, run in PowerShell:

   ```powershell
   python godot-project/tools/build_release.py --godot "C:\Godot4\Godot_v4.5-stable_win64_console.exe"
   ```

3. The script imports assets, runs every focused suite and full-scene validation with isolated data folders, exports the executable and resource pack together, launches the exported executable headlessly on Windows, and produces a checksum manifest and logs under `release/apex-windows/`.
4. Keep the matching `APEX-HORIZON.exe` and `APEX-HORIZON.pck` in the same folder. A standalone pack is only a development diagnostic.

The GitHub Actions workflow `.github/workflows/windows-release.yml` builds the branch on a Windows runner and publishes the portable pair, checksum manifest and graphical QA scripts. A successful workflow does not constitute GPU verification. If Actions is disabled, run the local command above.

## Graphics acceptance on the actual laptop

Launch the matching executable on Windows 11 with the GTX 1650. Use the Medium preset first, drive in both cockpit and chase cameras, travel through the city and service area, and inspect rain/night lighting. Test both steering and braking, load a mission, and verify that saving/reloading restores progress. Run:

```powershell
.\APEX-HORIZON.exe -- --benchmark
```

Use actual GPU identity and frame-time logs, not a headless run, to compare to the original 30–60 FPS target. A benchmark run must be graphical; the simulator rejects headless benchmarking. Until a matching Windows release and target laptop check pass, the latest source cannot be called release-ready.

## Adaptive graphical quality
In Settings, select the Medium preset and optionally enable **Adaptive resolution (45 FPS target)**. Automatic adjustment is opt-in and bounded to the selected preset's ceiling; traffic density and driving behavior remain independent. The benchmark locks manual scale and uses static rendered expressway/city/cockpit workloads, so it is not affected by adaptive scaling or personal saves. No automated benchmark is a substitute for real driving and visual inspection.

## Portable graphical QA on Windows

Extract every file from the latest successful workflow artifact into one writable folder. Double-click `RUN-GRAPHICAL-QA.cmd` while no other game instance is running. The launcher uses a per-process PowerShell execution policy only; it does not change your machine policy or install anything. It checks the matching executable and pack against the manifest, opens the game for five graphical benchmark scenarios, then captures 13 views including the cockpit, showroom, garage, upgrades, settings, photo mode, road, city, countryside, night and rain. Keep the game visible during both runs.

The timestamped `QA-.../` folder includes `summary.txt`, PNG files, benchmark/capture logs and a copy of the build manifest. It remains on your own computer; nothing is uploaded. Diagnostic runs skip personal save loading and writing. A failure exits nonzero rather than reporting a successful capture. The results describe the actual adapter and window resolution; a nominal 1080p profile name alone does not prove the display is running at that resolution.

This suite is a visual/performance diagnostic, not an interactive driving acceptance test. Review the images and test driving, controls, mission completion and persistence manually before calling the game fully release-ready.
