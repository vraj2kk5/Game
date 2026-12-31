import { describe, it, expect } from 'vitest';
import {
  VEHICLE_CATALOG,
  computeEffectiveSpec,
  createDefaultCustomization,
  createDefaultUpgrades,
  getVehicleById,
} from '@/vehicles/VehicleCatalog';
import { VehiclePhysics } from '@/physics/VehiclePhysics';
import { createDefaultSettings } from '@/save/SaveManager';

describe('VehiclePhysics', () => {
  it('accelerates smoothly and shifts gears in Automatic mode', () => {
    const base = getVehicleById('bavaria-m40');
    const custom = createDefaultCustomization(base);
    const eff = computeEffectiveSpec(base, createDefaultUpgrades(), custom);
    const phys = new VehiclePhysics(eff, custom);
    const settings = createDefaultSettings();

    for (let i = 0; i < 240; i++) {
      phys.step(
        0.02,
        {
          throttle: 1,
          brake: 0,
          steer: 0,
          clutch: 0,
          handbrake: false,
          shiftUp: false,
          shiftDown: false,
          toggleEngine: false,
        },
        { groundHeight: 0, surface: 'Asphalt', biome: 'City', bump: 0 },
        settings.controls,
        settings.ownership,
        'Clear'
      );
    }

    expect(phys.state.speedKmh).toBeGreaterThan(85);
    expect(phys.state.gear).toBeGreaterThan(1);
    expect(phys.state.odometerKm).toBeGreaterThan(0.05);
  });

  it('brakes faster on dry Asphalt than on Mud or HeavyRain', () => {
    const base = getVehicleById('marutis-sprinto');
    const custom = createDefaultCustomization(base);
    const eff = computeEffectiveSpec(base, createDefaultUpgrades(), custom);
    const settings = createDefaultSettings();

    const runBrakeTest = (surface: 'Asphalt' | 'Mud', weather: 'Clear' | 'HeavyRain') => {
      const phys = new VehiclePhysics(eff, custom);
      phys.state.velocity.z = -25; // 90 km/h forward (-Z)
      for (let i = 0; i < 60; i++) {
        phys.step(
          0.02,
          {
            throttle: 0,
            brake: 1,
            steer: 0,
            clutch: 0,
            handbrake: false,
            shiftUp: false,
            shiftDown: false,
            toggleEngine: false,
          },
          { groundHeight: 0, surface, biome: 'City', bump: 0 },
          settings.controls,
          settings.ownership,
          weather
        );
      }
      return phys.state.speedKmh;
    };

    const speedAfterDry = runBrakeTest('Asphalt', 'Clear');
    const speedAfterMud = runBrakeTest('Mud', 'HeavyRain');
    expect(speedAfterDry).toBeLessThan(speedAfterMud);
  });

  it('supports Manual transmission shifting and EV instant torque', () => {
    const ev = getVehicleById('volta-apex-plaid');
    const custom = createDefaultCustomization(ev);
    const eff = computeEffectiveSpec(ev, createDefaultUpgrades(), custom);
    const phys = new VehiclePhysics(eff, custom);
    expect(phys.getTorqueCurveFactor(0)).toBe(1.0);

    const settings = createDefaultSettings();
    settings.controls.transmission = 'Manual';

    const petrol = getVehicleById('hondai-civitas-r');
    const pCustom = createDefaultCustomization(petrol);
    const pEff = computeEffectiveSpec(petrol, createDefaultUpgrades(), pCustom);
    const pPhys = new VehiclePhysics(pEff, pCustom);

    pPhys.step(
      0.02,
      {
        throttle: 0.5,
        brake: 0,
        steer: 0,
        clutch: 1,
        handbrake: false,
        shiftUp: true,
        shiftDown: false,
        toggleEngine: false,
      },
      { groundHeight: 0, surface: 'Asphalt', biome: 'City', bump: 0 },
      settings.controls,
      settings.ownership,
      'Clear'
    );
    // Advance past shiftTimeSec
    for (let i = 0; i < 20; i++) {
      pPhys.step(
        0.02,
        {
          throttle: 0.5,
          brake: 0,
          steer: 0,
          clutch: 0,
          handbrake: false,
          shiftUp: false,
          shiftDown: false,
          toggleEngine: false,
        },
        { groundHeight: 0, surface: 'Asphalt', biome: 'City', bump: 0 },
        settings.controls,
        settings.ownership,
        'Clear'
      );
    }
    expect(pPhys.state.gear).toBe(2);
  });

  it('consumes fuel/battery when realisticFuelConsumption is enabled and applies collision damage', () => {
    const base = getVehicleById('tatrax-vega-ev');
    const custom = createDefaultCustomization(base);
    const eff = computeEffectiveSpec(base, createDefaultUpgrades(), custom);
    const phys = new VehiclePhysics(eff, custom);
    const settings = createDefaultSettings();
    settings.ownership.realisticFuelConsumption = true;
    settings.ownership.realisticDamage = true;

    for (let i = 0; i < 100; i++) {
      phys.step(
        0.02,
        {
          throttle: 1,
          brake: 0,
          steer: 0,
          clutch: 0,
          handbrake: false,
          shiftUp: false,
          shiftDown: false,
          toggleEngine: false,
        },
        { groundHeight: 0, surface: 'Asphalt', biome: 'City', bump: 0 },
        settings.controls,
        settings.ownership,
        'Clear'
      );
    }
    expect(phys.state.fuelOrBatteryPct).toBeLessThan(100);

    phys.applyCollision(0, 1, 18, true);
    expect(phys.state.damagePct).toBeGreaterThan(0);
    phys.repair();
    expect(phys.state.damagePct).toBe(0);
  });
});
