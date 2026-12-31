import * as THREE from 'three';
import { SaveData, VehicleCustomization, VehicleUpgrades } from '@/types/game';
import { SaveManager } from '@/save/SaveManager';
import {
  EffectiveVehicleSpec,
  computeEffectiveSpec,
  getVehicleById,
} from '@/vehicles/VehicleCatalog';
import { VehiclePhysics } from '@/physics/VehiclePhysics';
import { BuiltVehicle, VehicleBuilder } from '@/vehicles/VehicleBuilder';
import { VehicleAssetLoader } from '@/vehicles/VehicleAssetLoader';
import { CameraManager } from '@/camera/CameraManager';
import { InputManager } from '@/input/InputManager';
import { AudioEngine } from '@/audio/AudioEngine';
import { LANDMARKS, WorldManager } from '@/world/WorldManager';
import { TrafficManager } from '@/traffic/TrafficManager';
import { WeatherSystem } from '@/weather/WeatherSystem';
import { GameModeManager } from '@/modes/GameModeManager';
import { UIManager } from '@/ui/UIManager';

class DrivingSimulatorApp {
  private renderer: THREE.WebGLRenderer;
  private scene: THREE.Scene;
  private saveData: SaveData;

  private world: WorldManager;
  private traffic: TrafficManager;
  private weather: WeatherSystem;
  private modeManager: GameModeManager;
  private cameraManager: CameraManager;
  private input: InputManager;
  private audio: AudioEngine;
  private ui: UIManager;

  private currentSpec!: EffectiveVehicleSpec;
  private currentCustom!: VehicleCustomization;
  private physics!: VehiclePhysics;
  private builtVehicle: BuiltVehicle | null = null;

  private lastTime = performance.now();
  private elapsedTime = 0;
  private fps = 60;
  private autosaveTimer = 0;
  private isPaused = true;

  constructor() {
    const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
    const loaded = SaveManager.load();
    this.saveData = loaded.data;

    this.renderer = new THREE.WebGLRenderer({
      canvas,
      antialias: this.saveData.settings.graphics.antialiasing,
      powerPreference: 'high-performance',
    });
    this.renderer.shadowMap.enabled = this.saveData.settings.graphics.shadowsEnabled;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.05;
    this.applyRendererSettings();

    this.scene = new THREE.Scene();
    this.world = new WorldManager(this.scene);
    this.traffic = new TrafficManager(this.scene);
    this.weather = new WeatherSystem(this.scene);
    this.weather.weather = this.saveData.weather;
    this.weather.timeOfDay = this.saveData.timeOfDay;

    this.modeManager = new GameModeManager(this.scene);
    this.modeManager.setMode(this.saveData.gameMode);

    this.cameraManager = new CameraManager(window.innerWidth / window.innerHeight);
    this.cameraManager.configureMirrors(this.saveData.settings.graphics.mirrorQuality);

    this.input = new InputManager(canvas);
    this.audio = new AudioEngine();

    this.spawnPlayerVehicle(this.saveData.selectedVehicleId, this.saveData.playerPosition);

    this.ui = new UIManager(
      this.saveData,
      {
        onResumeOrStart: () => {
          this.audio.init();
          this.isPaused = false;
          this.ui.setScreen('Driving');
        },
        onSelectVehicle: (id) => {
          this.saveData.selectedVehicleId = id;
          const pos = this.physics.state.position;
          this.spawnPlayerVehicle(id, {
            x: pos.x,
            y: pos.y,
            z: pos.z,
            heading: this.physics.state.heading,
          });
          this.saveStateToDisk();
        },
        onUpdateCustomization: (id, custom) => {
          this.saveData.customizations[id] = custom;
          const pos = this.physics.state.position;
          this.spawnPlayerVehicle(id, {
            x: pos.x,
            y: pos.y,
            z: pos.z,
            heading: this.physics.state.heading,
          });
          this.saveStateToDisk();
        },
        onUpdateUpgrades: (id, upgrades) => {
          this.saveData.upgrades[id] = upgrades;
          const base = getVehicleById(id);
          this.currentCustom = this.saveData.customizations[id];
          this.currentSpec = computeEffectiveSpec(base, upgrades, this.currentCustom);
          this.physics.updateSpec(this.currentSpec, this.currentCustom);
          this.saveStateToDisk();
        },
        onRepairVehicle: () => {
          this.physics.repair();
          this.saveStateToDisk();
          this.ui.showToast('Vehicle Repaired & New Tires Fitted');
        },
        onWashVehicle: () => {
          this.physics.wash();
          this.saveStateToDisk();
          this.ui.showToast('Vehicle Washed');
        },
        onRefuelVehicle: () => {
          this.physics.refuelOrRecharge(100);
          this.saveStateToDisk();
          this.ui.showToast(
            this.currentSpec.fuelType === 'Electric' ? 'Battery Charged 100%' : 'Tank Refueled 100%'
          );
        },
        onSetMode: (mode) => {
          this.saveData.gameMode = mode;
          this.modeManager.setMode(mode);
          const spawn = this.modeManager.getSpawnForMode(mode);
          this.physics.resetPosition(spawn.x, spawn.y, spawn.z, spawn.heading);
          if (mode === 'Realistic') {
            this.saveData.settings.ownership.realisticFuelConsumption = true;
            this.saveData.settings.ownership.realisticDamage = true;
            this.saveData.settings.ownership.tireWearEnabled = true;
          } else if (mode === 'Sandbox' || mode === 'FreeRoam' || mode === 'TestDrive') {
            this.saveData.settings.ownership.realisticFuelConsumption = false;
            this.saveData.settings.ownership.realisticDamage = false;
          }
          this.saveStateToDisk();
        },
        onSetWeather: (w) => {
          this.saveData.weather = w;
          this.weather.weather = w;
          this.saveStateToDisk();
        },
        onSetTimePreset: (p) => {
          this.weather.setTimePreset(p);
          this.saveData.timeOfDay = this.weather.timeOfDay;
          this.saveStateToDisk();
        },
        onSetTimeOfDay: (h) => {
          this.weather.timeOfDay = h;
          this.saveData.timeOfDay = h;
        },
        onUpdateSettings: (settings) => {
          this.saveData.settings = settings;
          this.applyRendererSettings();
          this.weather.configureShadows(
            settings.graphics.shadowsEnabled,
            settings.graphics.shadowMapSize
          );
          this.cameraManager.configureMirrors(settings.graphics.mirrorQuality);
          // Rebuild vehicle so mirror textures re-bind cleanly
          const pos = this.physics.state.position;
          this.spawnPlayerVehicle(this.saveData.selectedVehicleId, {
            x: pos.x,
            y: pos.y,
            z: pos.z,
            heading: this.physics.state.heading,
          });
          this.saveStateToDisk();
        },
        onSetWaypoint: (lm) => {
          this.ui.showToast(lm ? `GPS Set: ${lm.name}` : 'GPS Cleared');
        },
        onTeleport: (x, z) => {
          this.physics.resetPosition(x, 0, z, 0);
          this.ui.showToast('Fast Traveled');
        },
        onManualSave: () => {
          this.saveStateToDisk();
        },
      },
      loaded.hasExistingSave
    );

    if (loaded.recoveredFromBackup) {
      this.ui.showToast('Recovered from backup save file', 4.0);
    }

    this.bindInputCallbacks();
    window.addEventListener('resize', this.handleResize);
    requestAnimationFrame(this.loop);
  }

  private applyRendererSettings(): void {
    const g = this.saveData.settings.graphics;
    const scale = Math.min(window.devicePixelRatio || 1, 1.5) * g.renderScale;
    this.renderer.setPixelRatio(scale);
    this.renderer.setSize(window.innerWidth, window.innerHeight);
    this.renderer.shadowMap.enabled = g.shadowsEnabled;
  }

  private spawnPlayerVehicle(
    id: string,
    pos: { x: number; y: number; z: number; heading: number }
  ): void {
    if (this.builtVehicle) {
      this.scene.remove(this.builtVehicle.root);
      this.builtVehicle.dispose();
    }

    const base = getVehicleById(id);
    const custom = this.saveData.customizations[id];
    const upgrades = this.saveData.upgrades[id];
    this.currentCustom = custom;
    this.currentSpec = computeEffectiveSpec(base, upgrades, custom);

    this.physics = new VehiclePhysics(this.currentSpec, custom, pos);
    const savedState = this.saveData.vehicleStates[id];
    if (savedState) {
      this.physics.state.odometerKm = savedState.odometerKm;
      this.physics.state.tripKm = savedState.tripKm;
      this.physics.state.fuelOrBatteryPct = savedState.fuelOrBatteryPct;
      this.physics.state.tireWearPct = savedState.tireWearPct;
      this.physics.state.damagePct = savedState.damagePct;
      this.physics.state.dirtPct = savedState.dirtPct;
    }

    this.builtVehicle = VehicleBuilder.build(
      this.currentSpec,
      custom,
      this.cameraManager.rearMirrorTarget?.texture ?? null,
      this.cameraManager.leftMirrorTarget?.texture ?? null,
      this.cameraManager.rightMirrorTarget?.texture ?? null
    );
    this.scene.add(this.builtVehicle.root);
    const proceduralRoot = this.builtVehicle.root;
    void VehicleAssetLoader.tryLoad(id).then((asset) => {
      if (asset.loaded && this.builtVehicle?.root === proceduralRoot) {
        proceduralRoot.add(asset.root);
      }
    });
  }

  private bindInputCallbacks(): void {
    this.input.setCallbacks({
      onCameraNext: () => {
        if (this.isPaused) return;
        const m = this.cameraManager.nextMode();
        this.ui.showToast(`Camera: ${m}`, 1.4);
      },
      onCameraPrev: () => {
        if (this.isPaused) return;
        const m = this.cameraManager.prevMode();
        this.ui.showToast(`Camera: ${m}`, 1.4);
      },
      onToggleHeadlights: () => {
        if (this.isPaused) return;
        this.physics.state.headlightsOn = !this.physics.state.headlightsOn;
      },
      onToggleHighBeams: () => {
        if (this.isPaused) return;
        this.physics.state.highBeamsOn = !this.physics.state.highBeamsOn;
      },
      onToggleWipers: () => {
        if (this.isPaused) return;
        this.physics.state.wipersOn = !this.physics.state.wipersOn;
      },
      onToggleLeftIndicator: () => {
        if (this.isPaused) return;
        this.physics.state.leftIndicator = !this.physics.state.leftIndicator;
        if (this.physics.state.leftIndicator) this.physics.state.rightIndicator = false;
      },
      onToggleRightIndicator: () => {
        if (this.isPaused) return;
        this.physics.state.rightIndicator = !this.physics.state.rightIndicator;
        if (this.physics.state.rightIndicator) this.physics.state.leftIndicator = false;
      },
      onToggleHazard: () => {
        if (this.isPaused) return;
        this.physics.state.hazardLights = !this.physics.state.hazardLights;
      },
      onToggleCruiseControl: () => {
        if (this.isPaused) return;
        if (this.physics.state.cruiseControlSpeedKmh !== null) {
          this.physics.state.cruiseControlSpeedKmh = null;
          this.ui.showToast('Cruise Control OFF', 1.4);
        } else if (this.physics.state.speedKmh > 25) {
          this.physics.state.cruiseControlSpeedKmh = this.physics.state.speedKmh;
          this.ui.showToast(
            `Cruise Control: ${Math.round(this.physics.state.speedKmh)} km/h`,
            1.6
          );
        }
      },
      onTogglePause: () => {
        if (this.ui.currentScreen === 'Driving') {
          this.isPaused = true;
          this.saveStateToDisk();
          this.ui.setScreen('Pause');
        } else if (this.ui.currentScreen !== 'MainMenu') {
          this.isPaused = false;
          this.ui.setScreen('Driving');
        }
      },
      onToggleMap: () => {
        if (this.ui.currentScreen === 'Driving') {
          this.isPaused = true;
          this.ui.setScreen('Map');
        } else if (this.ui.currentScreen === 'Map') {
          this.isPaused = false;
          this.ui.setScreen('Driving');
        }
      },
      onInteract: () => {
        if (this.isPaused) return;
        this.handleStationInteraction();
      },
      onResetVehicle: () => {
        if (this.isPaused) return;
        const p = this.physics.state.position;
        this.physics.resetPosition(p.x, 0, p.z, this.physics.state.heading);
        this.ui.showToast('Vehicle Recovered', 1.5);
      },
      onToggleHud: () => {
        if (this.isPaused) return;
        this.saveData.settings.hudMode =
          this.saveData.settings.hudMode === 'Detailed' ? 'Minimal' : 'Detailed';
        this.ui.render();
      },
    });
  }

  private handleStationInteraction(): void {
    const p = this.physics.state.position;
    for (const lm of LANDMARKS) {
      const dist = Math.hypot(p.x - lm.x, p.z - lm.z);
      if (dist < 14) {
        if (lm.type === 'PetrolPump' && this.currentSpec.fuelType !== 'Electric') {
          this.physics.refuelOrRecharge(100);
          this.ui.showToast('Refueled 100%!');
          return;
        }
        if (lm.type === 'EVCharger' && this.currentSpec.fuelType === 'Electric') {
          this.physics.refuelOrRecharge(100);
          this.ui.showToast('EV Battery Charged 100%!');
          return;
        }
        if (lm.type === 'Garage') {
          this.isPaused = true;
          this.ui.setScreen('Garage');
          return;
        }
        if (lm.type === 'Dealership') {
          this.isPaused = true;
          this.ui.setScreen('Vehicles');
          return;
        }
      }
    }
  }

  private saveStateToDisk(): void {
    const s = this.physics.state;
    this.saveData.playerPosition = {
      x: s.position.x,
      y: s.position.y,
      z: s.position.z,
      heading: s.heading,
    };
    this.saveData.vehicleStates[this.currentSpec.id] = {
      odometerKm: s.odometerKm,
      tripKm: s.tripKm,
      fuelOrBatteryPct: s.fuelOrBatteryPct,
      tireWearPct: s.tireWearPct,
      damagePct: s.damagePct,
      dirtPct: s.dirtPct,
    };
    SaveManager.save(this.saveData);
  }

  private handleResize = (): void => {
    this.cameraManager.resize(window.innerWidth / window.innerHeight);
    this.applyRendererSettings();
  };

  private loop = (now: number): void => {
    requestAnimationFrame(this.loop);

    const rawDt = Math.min(0.05, (now - this.lastTime) / 1000);
    this.lastTime = now;
    if (rawDt > 0) {
      this.fps = this.fps * 0.92 + (1 / rawDt) * 0.08;
    }

    const state = this.physics.state;

    if (!this.isPaused) {
      this.elapsedTime += rawDt;

      // 1. Input & Physics
      const physInput = this.input.pollPhysicsInput(rawDt, this.saveData.settings.controls);
      state.hornActive = this.input.isHornPressed();

      const surf = this.world.sampleSurface(state.position.x, state.position.z);
      const prevOdo = state.odometerKm;

      this.physics.step(
        rawDt,
        physInput,
        surf,
        this.saveData.settings.controls,
        this.saveData.settings.ownership,
        this.weather.weather
      );

      // Update career stats
      this.saveData.stats.totalDistanceKm += Math.max(0, state.odometerKm - prevOdo);
      this.saveData.stats.totalDriveTimeSec += rawDt;
      if (state.speedKmh > this.saveData.stats.topSpeedReachedKmh) {
        this.saveData.stats.topSpeedReachedKmh = state.speedKmh;
      }

      // 2. Collisions (World & Traffic)
      const colRadius = this.currentSpec.dimensions.width * 0.65;
      const worldHit = this.world.resolveCollisions(
        state.position.x,
        state.position.z,
        colRadius
      );
      if (worldHit.hit) {
        this.physics.applyCollision(
          worldHit.nx,
          worldHit.nz,
          state.speedMs,
          this.saveData.settings.ownership.realisticDamage
        );
        this.audio.playCollisionSound(state.speedMs);
        this.input.triggerVibration(
          Math.min(1, state.speedMs / 20),
          180,
          this.saveData.settings.controls.vibrationEnabled
        );
      }

      const trafHit = this.traffic.checkPlayerCollision(
        state.position.x,
        state.position.z,
        colRadius
      );
      if (trafHit.hit) {
        this.physics.applyCollision(
          trafHit.nx,
          trafHit.nz,
          state.speedMs,
          this.saveData.settings.ownership.realisticDamage
        );
        this.audio.playCollisionSound(state.speedMs);
        this.input.triggerVibration(
          Math.min(1, state.speedMs / 18),
          200,
          this.saveData.settings.controls.vibrationEnabled
        );
      }

      // 3. World, Traffic, Weather, GameMode
      this.world.update(
        state.position.x,
        state.position.z,
        this.saveData.settings.graphics.drawDistance,
        rawDt
      );
      this.traffic.update(
        rawDt,
        state.position.x,
        state.position.z,
        state.speedMs,
        this.saveData.settings.graphics.trafficDensity,
        this.saveData.settings.ownership.trafficEnabled,
        this.world,
        this.elapsedTime
      );
      this.weather.update(
        rawDt,
        state.position.x,
        state.position.z,
        this.saveData.settings.graphics.particlesEnabled,
        this.saveData.settings.graphics.drawDistance
      );

      const modeStatus = this.modeManager.update(rawDt, state);

      // 4. Visuals & Camera & Mirrors
      if (this.builtVehicle) {
        VehicleBuilder.syncVisuals(
          this.builtVehicle,
          state,
          this.currentSpec,
          this.currentCustom,
          this.weather.timeOfDay,
          rawDt,
          this.elapsedTime
        );

        const mouse = this.input.consumeMouseLook();
        this.cameraManager.applyMouseLook(
          mouse.dx,
          mouse.dy,
          mouse.wheel,
          this.saveData.settings.controls.invertYCamera
        );
        this.cameraManager.update(rawDt, state, this.builtVehicle, this.elapsedTime);
        this.cameraManager.renderMirrors(
          this.renderer,
          this.scene,
          state,
          this.builtVehicle
        );
      }

      // 5. Audio
      this.audio.update(
        state,
        this.currentSpec,
        this.saveData.settings.audio,
        this.weather.weather,
        this.cameraManager.isInteriorCamera(),
        this.elapsedTime
      );

      // 6. HUD
      this.ui.updateHud(
        rawDt,
        state,
        this.currentSpec,
        this.cameraManager.mode,
        this.fps,
        modeStatus,
        this.traffic.getAgentPositions(),
        this.elapsedTime
      );

      // 7. Autosave every 15 seconds
      this.autosaveTimer += rawDt;
      if (this.autosaveTimer >= 15) {
        this.autosaveTimer = 0;
        this.saveStateToDisk();
      }
    } else {
      // Background preview render behind menu
      this.world.update(
        state.position.x,
        state.position.z,
        this.saveData.settings.graphics.drawDistance,
        0.016
      );
      this.weather.update(
        0.016,
        state.position.x,
        state.position.z,
        false,
        this.saveData.settings.graphics.drawDistance
      );
      if (this.builtVehicle) {
        this.cameraManager.update(0.016, state, this.builtVehicle, this.elapsedTime);
      }
    }

    this.renderer.render(this.scene, this.cameraManager.mainCamera);
  };
}

new DrivingSimulatorApp();
