import * as THREE from 'three';
import { VehiclePhysicsState, VehicleSpec } from '@/types/game';

export class ProceduralTextures {
  private static cache = new Map<string, THREE.CanvasTexture>();

  public static getAsphaltTexture(): THREE.CanvasTexture {
    const key = 'asphalt';
    if (this.cache.has(key)) return this.cache.get(key)!;

    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 512;
    const ctx = canvas.getContext('2d')!;

    ctx.fillStyle = '#2d3035';
    ctx.fillRect(0, 0, 512, 512);

    // Aggregate speckle
    for (let i = 0; i < 12000; i++) {
      const x = Math.random() * 512;
      const y = Math.random() * 512;
      const v = 35 + Math.floor(Math.random() * 35);
      ctx.fillStyle = `rgb(${v},${v + 2},${v + 5})`;
      ctx.fillRect(x, y, 2, 2);
    }

    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.anisotropy = 4;
    this.cache.set(key, tex);
    return tex;
  }

  public static getGroundTexture(type: 'Grass' | 'Dirt' | 'Sand' | 'Concrete'): THREE.CanvasTexture {
    const key = `ground_${type}`;
    if (this.cache.has(key)) return this.cache.get(key)!;

    const canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 256;
    const ctx = canvas.getContext('2d')!;

    const base =
      type === 'Grass'
        ? '#3b6e3c'
        : type === 'Dirt'
          ? '#6f523b'
          : type === 'Sand'
            ? '#c9b37e'
            : '#8c9298';
    ctx.fillStyle = base;
    ctx.fillRect(0, 0, 256, 256);

    for (let i = 0; i < 4500; i++) {
      const x = Math.random() * 256;
      const y = Math.random() * 256;
      ctx.fillStyle =
        Math.random() > 0.5 ? 'rgba(255,255,255,0.06)' : 'rgba(0,0,0,0.08)';
      ctx.fillRect(x, y, 2, 2);
    }

    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(8, 8);
    this.cache.set(key, tex);
    return tex;
  }

  public static createNumberPlateTexture(plateText: string): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 64;
    const ctx = canvas.getContext('2d')!;

    ctx.fillStyle = '#f8f9fa';
    ctx.fillRect(0, 0, 256, 64);
    ctx.strokeStyle = '#111';
    ctx.lineWidth = 4;
    ctx.strokeRect(2, 2, 252, 60);

    // Blue IND strip
    ctx.fillStyle = '#00509d';
    ctx.fillRect(4, 4, 24, 56);
    ctx.fillStyle = '#fff';
    ctx.font = 'bold 11px sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('IND', 16, 46);

    ctx.fillStyle = '#111';
    ctx.font = 'bold 24px monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(plateText.slice(0, 14), 140, 34);

    const tex = new THREE.CanvasTexture(canvas);
    tex.needsUpdate = true;
    return tex;
  }

  public static createCarbonFiberTexture(): THREE.CanvasTexture {
    const key = 'carbon';
    if (this.cache.has(key)) return this.cache.get(key)!;

    const canvas = document.createElement('canvas');
    canvas.width = 64;
    canvas.height = 64;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#17191c';
    ctx.fillRect(0, 0, 64, 64);
    for (let y = 0; y < 64; y += 8) {
      for (let x = 0; x < 64; x += 8) {
        ctx.fillStyle = (x + y) % 16 === 0 ? '#23272e' : '#121417';
        ctx.fillRect(x, y, 7, 7);
      }
    }
    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(8, 8);
    this.cache.set(key, tex);
    return tex;
  }
}

/**
 * Real-time Digital Instrument Cluster + Infotainment Canvas Renderer
 * Rendered onto the 3D dashboard meshes inside the car!
 */
export class DashboardDisplayRenderer {
  public clusterCanvas: HTMLCanvasElement;
  public clusterCtx: CanvasRenderingContext2D;
  public clusterTexture: THREE.CanvasTexture;

  public infoCanvas: HTMLCanvasElement;
  public infoCtx: CanvasRenderingContext2D;
  public infoTexture: THREE.CanvasTexture;

  private frameCounter = 0;

  constructor() {
    this.clusterCanvas = document.createElement('canvas');
    this.clusterCanvas.width = 512;
    this.clusterCanvas.height = 192;
    this.clusterCtx = this.clusterCanvas.getContext('2d')!;
    this.clusterTexture = new THREE.CanvasTexture(this.clusterCanvas);

    this.infoCanvas = document.createElement('canvas');
    this.infoCanvas.width = 384;
    this.infoCanvas.height = 224;
    this.infoCtx = this.infoCanvas.getContext('2d')!;
    this.infoTexture = new THREE.CanvasTexture(this.infoCanvas);
  }

  public update(
    state: VehiclePhysicsState,
    spec: VehicleSpec,
    ambientColor: string,
    timeOfDay: number,
    blinkOn: boolean
  ): void {
    this.frameCounter++;
    // Update at ~30Hz for crisp gauges with minimal CPU overhead
    if (this.frameCounter % 2 !== 0) return;

    this.drawCluster(state, spec, ambientColor, blinkOn);
    this.drawInfotainment(state, spec, ambientColor, timeOfDay);
  }

  private drawCluster(
    state: VehiclePhysicsState,
    spec: VehicleSpec,
    accent: string,
    blinkOn: boolean
  ): void {
    const ctx = this.clusterCtx;
    const w = 512;
    const h = 192;

    ctx.fillStyle = '#090c12';
    ctx.fillRect(0, 0, w, h);

    if (!state.engineRunning && state.speedKmh < 1) {
      ctx.fillStyle = '#334155';
      ctx.font = 'bold 16px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('IGNITION OFF — PRESS [I] TO START', w / 2, h / 2);
      this.clusterTexture.needsUpdate = true;
      return;
    }

    // Left Dial: Tachometer (or EV Power)
    const lx = 110;
    const ly = 96;
    const r = 72;
    this.drawDial(
      ctx,
      lx,
      ly,
      r,
      state.rpm / Math.max(1, spec.maxRpm),
      accent,
      spec.fuelType === 'Electric' ? 'kW' : 'RPM',
      spec.fuelType === 'Electric'
        ? `${Math.round((state.rpm / spec.maxRpm) * spec.horsepower)}`
        : `${(state.rpm / 1000).toFixed(1)}k`,
      state.rpm >= spec.redlineRpm ? '#ef4444' : accent
    );

    // Right Dial: Speedometer
    const rx = 402;
    const ry = 96;
    this.drawDial(
      ctx,
      rx,
      ry,
      r,
      Math.min(1, state.speedKmh / Math.max(180, spec.topSpeedKmh)),
      '#38bdf8',
      'KM/H',
      `${Math.round(state.speedKmh)}`,
      '#38bdf8'
    );

    // Center Digital Display: Gear, Fuel/Battery, Odometer, Warnings
    ctx.fillStyle = '#111827';
    ctx.fillRect(198, 16, 116, 160);
    ctx.strokeStyle = accent;
    ctx.lineWidth = 1.5;
    ctx.strokeRect(198, 16, 116, 160);

    // Gear
    const gearLabel =
      state.gear === -1 ? 'R' : state.gear === 0 ? 'N' : `${state.gear}`;
    ctx.fillStyle = state.gear === -1 ? '#f59e0b' : '#ffffff';
    ctx.font = 'bold 42px monospace';
    ctx.textAlign = 'center';
    ctx.fillText(gearLabel, 256, 70);

    // Fuel / Battery bar
    ctx.fillStyle = '#1f2937';
    ctx.fillRect(212, 92, 88, 10);
    const fuelColor =
      state.fuelOrBatteryPct < 15
        ? '#ef4444'
        : spec.fuelType === 'Electric'
          ? '#10b981'
          : '#f59e0b';
    ctx.fillStyle = fuelColor;
    ctx.fillRect(212, 92, (88 * state.fuelOrBatteryPct) / 100, 10);
    ctx.fillStyle = '#9ca3af';
    ctx.font = '10px sans-serif';
    ctx.fillText(
      `${spec.fuelType === 'Electric' ? 'BAT' : 'FUEL'} ${Math.round(state.fuelOrBatteryPct)}%`,
      256,
      116
    );

    // Odometer & Temp
    ctx.fillStyle = '#cbd5e1';
    ctx.font = '11px monospace';
    ctx.fillText(`ODO ${state.odometerKm.toFixed(1)} km`, 256, 136);
    ctx.fillText(`ENG ${Math.round(state.engineTempC)}°C`, 256, 152);

    // Warning & Status Icons along top
    ctx.font = 'bold 11px sans-serif';
    if ((state.leftIndicator || state.hazardLights) && blinkOn) {
      ctx.fillStyle = '#22c55e';
      ctx.fillText('◀', 214, 34);
    }
    if ((state.rightIndicator || state.hazardLights) && blinkOn) {
      ctx.fillStyle = '#22c55e';
      ctx.fillText('▶', 298, 34);
    }
    if (state.handbrake) {
      ctx.fillStyle = '#ef4444';
      ctx.fillText('(P)', 214, 170);
    }
    if (state.absActive) {
      ctx.fillStyle = '#f59e0b';
      ctx.fillText('ABS', 244, 170);
    }
    if (state.tcsActive || state.escActive) {
      ctx.fillStyle = '#f59e0b';
      ctx.fillText('TCS', 274, 170);
    }
    if (state.headlightsOn) {
      ctx.fillStyle = state.highBeamsOn ? '#3b82f6' : '#22c55e';
      ctx.fillText('☀', 298, 170);
    }

    this.clusterTexture.needsUpdate = true;
  }

  private drawDial(
    ctx: CanvasRenderingContext2D,
    cx: number,
    cy: number,
    r: number,
    ratio: number,
    ringColor: string,
    unit: string,
    valueText: string,
    needleColor: string
  ): void {
    const startA = Math.PI * 0.75;
    const endA = Math.PI * 2.25;
    const clamped = Math.max(0, Math.min(1, ratio));

    // Background arc
    ctx.beginPath();
    ctx.arc(cx, cy, r, startA, endA);
    ctx.strokeStyle = '#1e293b';
    ctx.lineWidth = 8;
    ctx.stroke();

    // Active arc
    ctx.beginPath();
    ctx.arc(cx, cy, r, startA, startA + (endA - startA) * clamped);
    ctx.strokeStyle = ringColor;
    ctx.lineWidth = 8;
    ctx.stroke();

    // Needle
    const angle = startA + (endA - startA) * clamped;
    ctx.beginPath();
    ctx.moveTo(cx, cy);
    ctx.lineTo(cx + Math.cos(angle) * (r - 12), cy + Math.sin(angle) * (r - 12));
    ctx.strokeStyle = needleColor;
    ctx.lineWidth = 3;
    ctx.stroke();

    ctx.fillStyle = '#f8fafc';
    ctx.font = 'bold 24px monospace';
    ctx.textAlign = 'center';
    ctx.fillText(valueText, cx, cy + 8);

    ctx.fillStyle = '#94a3b8';
    ctx.font = '11px sans-serif';
    ctx.fillText(unit, cx, cy + 26);
  }

  private drawInfotainment(
    state: VehiclePhysicsState,
    spec: VehicleSpec,
    accent: string,
    timeOfDay: number
  ): void {
    const ctx = this.infoCtx;
    const w = 384;
    const h = 224;

    ctx.fillStyle = '#0f172a';
    ctx.fillRect(0, 0, w, h);

    // Header bar
    ctx.fillStyle = '#1e293b';
    ctx.fillRect(0, 0, w, 34);
    const hrs = Math.floor(timeOfDay);
    const mins = Math.floor((timeOfDay - hrs) * 60);
    const timeStr = `${hrs.toString().padStart(2, '0')}:${mins.toString().padStart(2, '0')}`;
    ctx.fillStyle = '#f8fafc';
    ctx.font = 'bold 14px sans-serif';
    ctx.textAlign = 'left';
    ctx.fillText(`${spec.brand} OS`, 14, 22);
    ctx.textAlign = 'right';
    ctx.fillText(timeStr, w - 14, 22);

    // Left: Mini Navigation Radar
    ctx.fillStyle = '#0b1120';
    ctx.fillRect(14, 48, 170, 160);
    ctx.strokeStyle = '#334155';
    ctx.strokeRect(14, 48, 170, 160);

    // Grid lines
    ctx.strokeStyle = 'rgba(56, 189, 248, 0.15)';
    ctx.beginPath();
    ctx.moveTo(99, 48);
    ctx.lineTo(99, 208);
    ctx.moveTo(14, 128);
    ctx.lineTo(184, 128);
    ctx.stroke();

    // Car arrow
    ctx.fillStyle = accent;
    ctx.beginPath();
    ctx.moveTo(99, 114);
    ctx.lineTo(90, 136);
    ctx.lineTo(99, 131);
    ctx.lineTo(108, 136);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = '#94a3b8';
    ctx.font = '11px sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(`BIOME: ${state.biome.toUpperCase()}`, 99, 198);

    // Right: Vehicle Telemetry
    ctx.textAlign = 'left';
    ctx.fillStyle = '#e2e8f0';
    ctx.font = 'bold 14px sans-serif';
    ctx.fillText(spec.name, 200, 66);

    ctx.fillStyle = '#94a3b8';
    ctx.font = '12px sans-serif';
    ctx.fillText(`Surface: ${state.surface}`, 200, 92);
    ctx.fillText(`Tire Wear: ${Math.round(state.tireWearPct)}%`, 200, 114);
    ctx.fillText(`Damage: ${Math.round(state.damagePct)}%`, 200, 136);
    ctx.fillText(
      `Cruise: ${state.cruiseControlSpeedKmh ? Math.round(state.cruiseControlSpeedKmh) + ' km/h' : 'OFF'}`,
      200,
      158
    );
    ctx.fillText(`Wipers: ${state.wipersOn ? 'ON' : 'OFF'}`, 200, 180);

    this.infoTexture.needsUpdate = true;
  }

  public dispose(): void {
    this.clusterTexture.dispose();
    this.infoTexture.dispose();
  }
}
