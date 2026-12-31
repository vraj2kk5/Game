# Project Continuation Context — APEX HORIZON (Open-World Driving Simulator)

> **Purpose**: Give this file to any AI assistant or developer to immediately continue development without re-auditing from scratch.

---

## 1. Project Overview & Constraints
- **Project Location**: `/home/antigravity/open-world-driving-sim`
- **Target Hardware & OS**: ASUS ROG Strix, AMD Ryzen 7, NVIDIA GTX 1650, Windows 11 (target 30–60 FPS @ 1080p).
- **Hard Constraints**:
  - 100% offline-capable, zero paid assets, zero paid APIs, zero paid plugins, zero mandatory cloud services.
  - Only free/open-source libraries and procedural/CC0 assets.
  - Personal-use simulator (no grinding, no microtransactions).

## 2. Technology Stack
- **3D Engine**: Three.js `^0.172.0` (WebGL2, ACESFilmicToneMapping, PCFSoftShadowMap, `WebGLRenderTarget` mirrors)
- **Language & Tooling**: TypeScript `5.x`, Vite `6.x`, Vitest `2.x` (`jsdom` environment)
- **Audio**: Procedural Web Audio API synthesizer (`src/audio/AudioEngine.ts`)
- **Input**: Keyboard, Mouse, Web Gamepad API (Xbox, PlayStation, Steering Wheels)
- **Desktop Packaging**: Electron (`electron/main.cjs`, `electron-builder.yml`) for Windows 11 `.exe` (NSIS + Portable)

## 3. Codebase Architecture
```
open-world-driving-sim/
├── index.html                        # Entry HTML + inline SVG favicon
├── package.json                      # Scripts: dev, build, test, preview, build:win
├── tsconfig.json                     # Strict TS config with @/* -> src/*
├── vite.config.ts                    # Relative base './' for offline & Electron
├── electron/main.cjs                 # Electron window + GPU/WebGL flags
├── electron-builder.yml              # Windows x64 portable + NSIS installer config
├── DEVELOPMENT_PROGRESS.md           # Phase-by-phase checklist
├── TESTING_REPORT.md                 # Automated + Browser QA + manual test checklist
├── ASSET_LICENSES.md                 # All libraries & procedural asset licenses
├── README.md                         # Setup, controls, and Windows build guide
├── CONTINUATION_CONTEXT.md           # This handoff document
├── tests/
│   ├── physics.test.ts               # 4 tests: auto/manual shifting, surface braking, EV torque, fuel/damage
│   └── catalog_save.test.ts          # 5 tests: 17-car catalog, upgrades, runtime registration, save/backup recovery
└── src/
    ├── main.ts                       # App bootstrap, 60fps loop, collisions, autosave, station interaction
    ├── types/game.ts                 # All TypeScript interfaces & types
    ├── vehicles/
    │   ├── VehicleCatalog.ts         # 17 vehicles + registerVehicle() + computeEffectiveSpec()
    │   └── VehicleBuilder.ts         # Procedural 3D chassis, wheels, lights, wipers, pedals, mirrors, cluster
    ├── physics/
    │   └── VehiclePhysics.ts         # Torque curves, auto/manual/clutch, ABS/TCS/ESC, FWD/RWD/AWD/4WD, drift, grip
    ├── camera/
    │   └── CameraManager.ts          # 7 cameras (ThirdPerson, FirstPerson, Dashboard, Bonnet, Cinematic, Free, RearView) + mirror render targets
    ├── audio/
    │   └── AudioEngine.ts            # 9 engine profiles, turbo/BOV, tire squeal, wind/road/rain, horn, cabin lowpass filter
    ├── input/
    │   └── InputManager.ts           # Keyboard, mouse look, Gamepad API (deadzone, sensitivity, vibration)
    ├── world/
    │   └── WorldManager.ts           # 160m chunk streaming, 9 biomes, 12 GPS landmarks, signals, roundabout, tunnel, colliders
    ├── traffic/
    │   └── TrafficManager.ts         # 7 AI types (Car, Truck, Bus, Motorcycle, AutoRickshaw, Van, Emergency)
    ├── weather/
    │   └── WeatherSystem.ts          # Sunrise/Day/Sunset/Night + Clear/Cloudy/Rain/HeavyRain/Thunderstorm/Fog
    ├── modes/
    │   └── GameModeManager.ts        # 8 modes (FreeRoam, Realistic, Highway, OffRoad, TestDrive, Racing, Parking, Sandbox)
    ├── save/
    │   └── SaveManager.ts            # LocalStorage save + backup slot + corruption recovery + GTX 1650 presets
    ├── utils/
    │   └── ProceduralTextures.ts     # Asphalt/ground/carbon/plate textures + live DashboardDisplayRenderer
    └── ui/
        ├── styles.css                # Glassmorphic automotive UI & HUD styling
        └── UIManager.ts              # Main Menu, Showroom, Garage, World Map, Settings, Minimal/Detailed HUD & Minimap
```

## 4. Current Status & Verified Baseline
- **Build**: `npm run build` (`tsc && vite build`) passes cleanly (0 errors).
- **Tests**: `npm test` (`vitest run`) passes **9/9 tests** in `tests/physics.test.ts` and `tests/catalog_save.test.ts`.
- **Browser QA**: Verified Main Menu, 3D WebGL2 canvas, `FirstPerson` interior camera, driving physics, Pause menu, Garage, and World Map.
- **Note on `VehiclePhysics.ts`**: Fixed automatic transmission upshift cascade during shift (`shiftCooldown` + ECU rev-matching toward next gear's `coupledRpm`).
- **Note on `VehicleBuilder.ts`**: Raised `dashY` and `steeringWheel` above `lowerBody` height so the full interior is unobstructed in `FirstPerson` view.

## 5. Commands for Continuation
```bash
cd open-world-driving-sim
npm install
npm test          # Run Vitest unit/integration suite
npm run build     # Type-check + production bundle to dist/
npm run dev       # Start local dev server (open http://localhost:5173 on your machine)
npm run build:win # On Windows 11: package standalone .exe into release/
```

## 6. Recommended Next Enhancements (Optional)
1. **3D Art Upgrade**: Optionally load free CC0 `.glb` vehicle/interior/building models using Three.js `GLTFLoader` while keeping `VehicleBuilder.ts` as fallback.
2. **Road & Terrain Variety**: Add multi-level highway interchanges, banked mountain curves, and dynamic streetlamp point-lights at night (pooled for GTX 1650).
3. **Additional Race Tracks & Drag Strip**: Expand `GameModeManager.ts` with multiple selectable circuits and a 1/4-mile drag strip.
4. **Windows `.exe` Build**: Run `npm install --save-dev electron electron-builder && npm run build:win` directly on Windows 11 to generate the installer/portable `.exe`.

## 7. Verified Phase 8-9 State
- Test suite: 10/10 passing.
- Production build: passing.
- Catalog: 30 vehicles.
- Asset loading: optional `.glb` support through `VehicleAssetLoader.ts`; missing assets fall back to procedural models.
- Windows packaging: portable and NSIS `.exe` artifacts generated in `release/`.
