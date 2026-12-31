// @vitest-environment jsdom
import { describe, it, expect, beforeEach } from 'vitest';
import {
  VEHICLE_CATALOG,
  computeEffectiveSpec,
  createDefaultCustomization,
  createDefaultUpgrades,
  getVehicleById,
  registerVehicle,
} from '@/vehicles/VehicleCatalog';
import { SaveManager, createDefaultSaveData } from '@/save/SaveManager';
import { VehicleAssetLoader } from '@/vehicles/VehicleAssetLoader';

describe('VehicleCatalog & Upgrades', () => {
  it('contains at least 30 distinct vehicles across all required categories', () => {
    expect(VEHICLE_CATALOG.length).toBeGreaterThanOrEqual(30);
    const categories = new Set(VEHICLE_CATALOG.map((v) => v.category));
    expect(categories.has('Hatchback')).toBe(true);
    expect(categories.has('Sedan')).toBe(true);
    expect(categories.has('SUV')).toBe(true);
    expect(categories.has('Luxury')).toBe(true);
    expect(categories.has('Sports')).toBe(true);
    expect(categories.has('Supercar')).toBe(true);
    expect(categories.has('Electric')).toBe(true);
    expect(categories.has('Off-Road')).toBe(true);
  });

  it('applies performance upgrades to actual horsepower, mass, and shift time', () => {
    const base = getVehicleById('hondai-civitas-r');
    const custom = createDefaultCustomization(base);
    const stock = computeEffectiveSpec(base, createDefaultUpgrades(), custom);

    const tunedUpg = createDefaultUpgrades();
    tunedUpg.ecuStage = 3;
    tunedUpg.forcedInduction = 'TwinTurbo';
    tunedUpg.weightReductionLevel = 2;
    tunedUpg.transmissionLevel = 2;

    const tuned = computeEffectiveSpec(base, tunedUpg, custom);
    expect(tuned.horsepower).toBeGreaterThan(stock.horsepower * 1.4);
    expect(tuned.massKg).toBeLessThan(stock.massKg);
    expect(tuned.shiftTimeSec).toBeLessThan(stock.shiftTimeSec);
  });

  it('supports runtime vehicle registration without modifying core code', () => {
    const base = getVehicleById('marutis-sprinto');
    registerVehicle({
      ...base,
      id: 'custom-test-car',
      name: 'Test Prototype',
    });
    expect(getVehicleById('custom-test-car').name).toBe('Test Prototype');
  });

  it('falls back safely when no GLB vehicle asset is available', async () => {
    const originalFetch = globalThis.fetch;
    globalThis.fetch = async () => new Response(null, { status: 404 });
    try {
      const result = await VehicleAssetLoader.tryLoad('missing-test-vehicle');
      expect(result.loaded).toBe(false);
      expect(result.root).toBeNull();
    } finally {
      globalThis.fetch = originalFetch;
    }
  });
});

describe('SaveManager Persistence & Backup Recovery', () => {
  beforeEach(() => {
    localStorage.clear();
  });

  it('saves and loads data reliably', () => {
    const data = createDefaultSaveData();
    data.selectedVehicleId = 'weissach-gt3';
    data.stats.topSpeedReachedKmh = 295;
    expect(SaveManager.save(data)).toBe(true);

    const loaded = SaveManager.load();
    expect(loaded.hasExistingSave).toBe(true);
    expect(loaded.recoveredFromBackup).toBe(false);
    expect(loaded.data.selectedVehicleId).toBe('weissach-gt3');
    expect(loaded.data.stats.topSpeedReachedKmh).toBe(295);
  });

  it('recovers from backup when primary save is corrupted', () => {
    const d1 = createDefaultSaveData();
    d1.selectedVehicleId = 'molsheim-mistral';
    SaveManager.save(d1);

    const d2 = createDefaultSaveData();
    d2.selectedVehicleId = 'tatrax-vega-ev';
    SaveManager.save(d2);

    // Corrupt primary save
    localStorage.setItem('apex_horizon_save_v1', '{CORRUPT_JSON');

    const loaded = SaveManager.load();
    expect(loaded.recoveredFromBackup).toBe(true);
    expect(loaded.data.selectedVehicleId).toBe('molsheim-mistral');
  });
});
