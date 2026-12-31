import {
  GameSettings,
  GraphicsPreset,
  GraphicsSettings,
  SaveData,
} from '@/types/game';
import {
  VEHICLE_CATALOG,
  createDefaultCustomization,
  createDefaultUpgrades,
} from '@/vehicles/VehicleCatalog';

const SAVE_KEY = 'apex_horizon_save_v1';
const BACKUP_KEY = 'apex_horizon_save_backup_v1';

export const GRAPHICS_PRESETS: Record<
  Exclude<GraphicsPreset, 'Custom'>,
  GraphicsSettings
> = {
  VeryLow: {
    preset: 'VeryLow',
    renderScale: 0.7,
    shadowsEnabled: false,
    shadowMapSize: 512,
    drawDistance: 190,
    trafficDensity: 0.25,
    mirrorQuality: 'Off',
    antialiasing: false,
    particlesEnabled: false,
    targetFps: 60,
  },
  Low: {
    preset: 'Low',
    renderScale: 0.85,
    shadowsEnabled: true,
    shadowMapSize: 512,
    drawDistance: 240,
    trafficDensity: 0.45,
    mirrorQuality: 'Low',
    antialiasing: false,
    particlesEnabled: true,
    targetFps: 60,
  },
  Medium: {
    preset: 'Medium',
    renderScale: 1.0,
    shadowsEnabled: true,
    shadowMapSize: 1024,
    drawDistance: 320,
    trafficDensity: 0.65,
    mirrorQuality: 'Medium',
    antialiasing: true,
    particlesEnabled: true,
    targetFps: 60,
  },
  High: {
    preset: 'High',
    renderScale: 1.0,
    shadowsEnabled: true,
    shadowMapSize: 2048,
    drawDistance: 420,
    trafficDensity: 0.85,
    mirrorQuality: 'High',
    antialiasing: true,
    particlesEnabled: true,
    targetFps: 60,
  },
  Ultra: {
    preset: 'Ultra',
    renderScale: 1.15,
    shadowsEnabled: true,
    shadowMapSize: 2048,
    drawDistance: 540,
    trafficDensity: 1.0,
    mirrorQuality: 'High',
    antialiasing: true,
    particlesEnabled: true,
    targetFps: 60,
  },
};

export function createDefaultSettings(): GameSettings {
  return {
    graphics: { ...GRAPHICS_PRESETS.Medium },
    controls: {
      steeringSensitivity: 1.0,
      steeringLinearity: 1.2,
      gamepadDeadzone: 0.08,
      vibrationEnabled: true,
      invertYCamera: false,
      transmission: 'Automatic',
      drivingMode: 'Simulation',
      absEnabled: true,
      tcsEnabled: true,
      escEnabled: true,
    },
    ownership: {
      realisticFuelConsumption: false,
      realisticDamage: false,
      tireWearEnabled: false,
      trafficEnabled: true,
      trafficRulesStrict: false,
    },
    audio: {
      masterVolume: 0.75,
      engineVolume: 0.85,
      environmentVolume: 0.65,
      effectsVolume: 0.8,
      muted: false,
    },
    hudMode: 'Detailed',
    units: 'KMH',
  };
}

export function createDefaultSaveData(): SaveData {
  const defaultCar = VEHICLE_CATALOG[0];
  const customizations: SaveData['customizations'] = {};
  const upgrades: SaveData['upgrades'] = {};
  const vehicleStates: SaveData['vehicleStates'] = {};

  for (const v of VEHICLE_CATALOG) {
    customizations[v.id] = createDefaultCustomization(v);
    upgrades[v.id] = createDefaultUpgrades();
    vehicleStates[v.id] = {
      odometerKm: 0,
      tripKm: 0,
      fuelOrBatteryPct: 100,
      tireWearPct: 100,
      damagePct: 0,
      dirtPct: 0,
    };
  }

  return {
    version: 1,
    timestamp: Date.now(),
    selectedVehicleId: defaultCar.id,
    playerPosition: { x: 4, y: 0, z: 12, heading: 0 },
    gameMode: 'FreeRoam',
    weather: 'Clear',
    timeOfDay: 13.0,
    customizations,
    upgrades,
    vehicleStates,
    stats: {
      totalDistanceKm: 0,
      topSpeedReachedKmh: 0,
      totalDriveTimeSec: 0,
      racesCompleted: 0,
      parkingChallengesCompleted: 0,
    },
    settings: createDefaultSettings(),
  };
}

export class SaveManager {
  public static load(): { data: SaveData; recoveredFromBackup: boolean; hasExistingSave: boolean } {
    const primaryRaw = localStorage.getItem(SAVE_KEY);
    if (primaryRaw) {
      const parsed = this.tryParse(primaryRaw);
      if (parsed) {
        return { data: this.migrateAndFill(parsed), recoveredFromBackup: false, hasExistingSave: true };
      }
    }

    // Attempt backup recovery if primary was corrupted
    const backupRaw = localStorage.getItem(BACKUP_KEY);
    if (backupRaw) {
      const parsedBackup = this.tryParse(backupRaw);
      if (parsedBackup) {
        return { data: this.migrateAndFill(parsedBackup), recoveredFromBackup: true, hasExistingSave: true };
      }
    }

    return { data: createDefaultSaveData(), recoveredFromBackup: false, hasExistingSave: false };
  }

  public static save(data: SaveData): boolean {
    try {
      data.timestamp = Date.now();
      const json = JSON.stringify(data);
      const prev = localStorage.getItem(SAVE_KEY);
      if (prev && this.tryParse(prev)) {
        localStorage.setItem(BACKUP_KEY, prev);
      }
      localStorage.setItem(SAVE_KEY, json);
      return true;
    } catch {
      return false;
    }
  }

  private static tryParse(raw: string): SaveData | null {
    try {
      const obj = JSON.parse(raw);
      if (obj && typeof obj === 'object' && obj.version && obj.selectedVehicleId) {
        return obj as SaveData;
      }
      return null;
    } catch {
      return null;
    }
  }

  private static migrateAndFill(loaded: SaveData): SaveData {
    const def = createDefaultSaveData();
    return {
      ...def,
      ...loaded,
      settings: {
        ...def.settings,
        ...(loaded.settings || {}),
        graphics: { ...def.settings.graphics, ...(loaded.settings?.graphics || {}) },
        controls: { ...def.settings.controls, ...(loaded.settings?.controls || {}) },
        ownership: { ...def.settings.ownership, ...(loaded.settings?.ownership || {}) },
        audio: { ...def.settings.audio, ...(loaded.settings?.audio || {}) },
      },
      customizations: { ...def.customizations, ...(loaded.customizations || {}) },
      upgrades: { ...def.upgrades, ...(loaded.upgrades || {}) },
      vehicleStates: { ...def.vehicleStates, ...(loaded.vehicleStates || {}) },
      stats: { ...def.stats, ...(loaded.stats || {}) },
    };
  }
}
