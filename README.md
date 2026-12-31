# APEX HORIZON — Open-World Driving Simulator

A realistic, 100% offline open-world driving simulator built with **Three.js (WebGL2)**, **TypeScript**, **Web Audio API**, and **Electron**, tuned for **Windows 11 + AMD Ryzen 7 + NVIDIA GTX 1650 (1080p 30–60 FPS)**.

## Features
- **17 Distinct Vehicles** across Hatchbacks, Sedans, SUVs, Luxury, Sports, Supercars, Electric, and Off-Road categories (extensible via `src/vehicles/VehicleCatalog.ts`).
- **Detailed 3D Car Interiors**: Animated steering wheel, throttle/brake/clutch pedals, handbrake, windshield wipers, digital instrument cluster, infotainment screen, interior ambient lighting, and real-time working rear-view & side mirrors.
- **Advanced Vehicle Physics**: RPM-based torque curves, Automatic & Manual transmission with clutch, ABS/TCS/ESC, FWD/RWD/AWD/4WD behavior, weight transfer, drifting, surface grip (Asphalt, Wet, Dirt, Gravel, Mud, Sand), and 3 driving modes (`Arcade`, `Simulation`, `Hardcore`).
- **Procedural Web Audio**: Engine startup/shutdown, 9 distinct engine sound profiles, turbo spool & blow-off valve, tire squeal, wind/road noise, rain, horn, indicators, collision sounds, and interior cabin acoustic filtering.
- **Chunked Open World**: Modern City, Indian-style roads (speed breakers, painted curbs, bazaar), Expressways & Toll Plaza, Residential, Villages, Mountain Tunnel, Forest Trails, Coastal Bridge, Industrial Zone, Petrol Pumps, EV Chargers, Dealerships, Garages, Traffic Signals, and Roundabouts.
- **Dynamic AI Traffic**: Cars, Trucks, Buses, Motorcycles, Auto-Rickshaws, Commercial Vans, and Emergency Vehicles with signal compliance and collision avoidance.
- **Garage & Upgrades**: Exterior, Interior, and Performance upgrades (ECU, Turbo/Supercharger, Transmission, Brakes, Suspension, Exhaust, Weight Reduction) that genuinely affect physics & sound.
- **8 Game Modes**: Free Roam, Realistic Driving, Highway Driving, Off-Road Driving, Test Drive, Circuit Racing, Parking Challenge, and Sandbox.

## Installation & Launch

### Option 1: Run Locally in Browser (Fastest)
```bash
npm install
npm run dev
```
Open `http://localhost:5173` in Chrome, Edge, or Firefox (hardware GPU acceleration enabled).

### Option 2: Build Windows 11 `.exe` (Standalone Offline App)
On Windows 11:
```bash
npm install
npm install --save-dev electron electron-builder
npm run build:win
```
The portable `.exe` and NSIS installer will be generated in `release/`.

## Controls
- **W / ↑**: Accelerate &nbsp;|&nbsp; **S / ↓**: Brake / Reverse &nbsp;|&nbsp; **A / D or ← / →**: Steer
- **Space**: Handbrake &nbsp;|&nbsp; **N / Z**: Shift Up / Down (Manual) &nbsp;|&nbsp; **Shift**: Clutch
- **C / V**: Cycle 7 Camera Modes (Third-Person, First-Person Interior, Dashboard, Bonnet, Cinematic, Free, Rear-View)
- **I**: Engine Ignition &nbsp;|&nbsp; **L / K**: Headlights / High Beams &nbsp;|&nbsp; **Q / E / X**: Indicators / Hazards
- **P**: Windshield Wipers &nbsp;|&nbsp; **G**: Horn &nbsp;|&nbsp; **U**: Cruise Control
- **F**: Interact (Refuel / EV Charge / Garage / Dealership) &nbsp;|&nbsp; **M**: World Map & GPS &nbsp;|&nbsp; **R**: Recover Car &nbsp;|&nbsp; **H**: Toggle HUD
- **Gamepad / Steering Wheel**: Plug-and-play via Web Gamepad API (Xbox, PlayStation, Racing Wheels).
