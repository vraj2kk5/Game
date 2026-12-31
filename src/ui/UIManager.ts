import {
  CameraMode,
  GameModeType,
  GameSettings,
  GraphicsPreset,
  Landmark,
  SaveData,
  TimePreset,
  VehicleCategory,
  VehicleCustomization,
  VehiclePhysicsState,
  VehicleSpec,
  VehicleUpgrades,
  WeatherType,
} from '@/types/game';
import {
  VEHICLE_CATALOG,
  computeEffectiveSpec,
  getVehicleById,
} from '@/vehicles/VehicleCatalog';
import { GRAPHICS_PRESETS } from '@/save/SaveManager';
import { CHUNK_SIZE, LANDMARKS } from '@/world/WorldManager';
import { ModeStatus } from '@/modes/GameModeManager';
import { TrafficVehicleType } from '@/traffic/TrafficManager';

export type ScreenName =
  | 'Driving'
  | 'MainMenu'
  | 'Pause'
  | 'Vehicles'
  | 'Garage'
  | 'Map'
  | 'Modes'
  | 'Settings';

export interface UIActions {
  onResumeOrStart: () => void;
  onSelectVehicle: (id: string) => void;
  onUpdateCustomization: (id: string, custom: VehicleCustomization) => void;
  onUpdateUpgrades: (id: string, upgrades: VehicleUpgrades) => void;
  onRepairVehicle: () => void;
  onWashVehicle: () => void;
  onRefuelVehicle: () => void;
  onSetMode: (mode: GameModeType) => void;
  onSetWeather: (weather: WeatherType) => void;
  onSetTimePreset: (preset: TimePreset) => void;
  onSetTimeOfDay: (hour: number) => void;
  onUpdateSettings: (settings: GameSettings) => void;
  onSetWaypoint: (landmark: Landmark | null) => void;
  onTeleport: (x: number, z: number) => void;
  onManualSave: () => void;
}

export class UIManager {
  private root: HTMLElement;
  public currentScreen: ScreenName = 'MainMenu';
  private vehicleFilter: VehicleCategory | 'All' = 'All';
  private garageTab: 'Exterior' | 'Performance' | 'Interior' | 'Service' = 'Exterior';
  private settingsTab: 'Graphics' | 'Controls' | 'Realism' | 'WeatherTime' | 'Audio' = 'Graphics';

  // Live HUD elements
  private minimapCanvas: HTMLCanvasElement | null = null;
  private minimapCtx: CanvasRenderingContext2D | null = null;
  private hudRefs: Record<string, HTMLElement | null> = {};

  public activeWaypoint: Landmark | null = null;
  public toastMessage = '';
  private toastTimer = 0;

  constructor(
    private saveData: SaveData,
    private actions: UIActions,
    private hasExistingSave: boolean
  ) {
    this.root = document.getElementById('ui-root')!;
    this.render();
  }

  public showToast(msg: string, duration = 2.6): void {
    this.toastMessage = msg;
    this.toastTimer = duration;
    const el = this.hudRefs['toast'];
    if (el) {
      el.textContent = msg;
      el.style.display = 'block';
    }
  }

  public setScreen(screen: ScreenName): void {
    this.currentScreen = screen;
    this.render();
  }

  public render(): void {
    if (this.currentScreen === 'Driving') {
      this.renderDrivingHud();
      return;
    }

    const screenTitles: Record<ScreenName, string> = {
      Driving: '',
      MainMenu: 'MAIN MENU',
      Pause: 'PAUSED',
      Vehicles: 'VEHICLE SHOWROOM',
      Garage: 'APEX CUSTOMS GARAGE',
      Map: 'WORLD MAP & GPS',
      Modes: 'GAME MODES',
      Settings: 'SETTINGS & ENVIRONMENT',
    };

    const isPausedOrSub = this.currentScreen !== 'MainMenu';
    const spec = getVehicleById(this.saveData.selectedVehicleId);

    this.root.innerHTML = `
      <div class="overlay-screen">
        <div class="brand-header">
          <div>
            <div class="brand-title">APEX HORIZON</div>
            <div class="brand-sub">Open-World Driving Simulator • ${screenTitles[this.currentScreen]}</div>
          </div>
          <div style="display:flex; gap:10px; align-items:center;">
            <span class="badge">${spec.brand} ${spec.name}</span>
            ${
              isPausedOrSub
                ? `<button class="btn btn-primary" id="btn-drive-now">Drive Now ▶</button>`
                : ''
            }
          </div>
        </div>
        <div class="menu-grid">
          <div class="menu-nav">
            ${
              this.currentScreen === 'MainMenu'
                ? `<button class="btn btn-primary" id="nav-continue">${
                    this.hasExistingSave ? 'Continue Game ▶' : 'Start Driving ▶'
                  }</button>`
                : `<button class="btn btn-primary" id="nav-continue">Resume Driving ▶</button>`
            }
            <button class="btn" id="nav-vehicles"><span>🚗 Vehicle Selection</span><span class="badge">${VEHICLE_CATALOG.length}</span></button>
            <button class="btn" id="nav-garage"><span>🔧 Garage & Upgrades</span></button>
            <button class="btn" id="nav-map"><span>🗺️ World Map & GPS</span></button>
            <button class="btn" id="nav-modes"><span>🏁 Game Modes</span><span class="badge">${this.saveData.gameMode}</span></button>
            <button class="btn" id="nav-settings"><span>⚙️ Settings & Weather</span></button>
            <button class="btn" id="nav-save"><span>💾 Save Progress</span></button>
          </div>
          <div class="panel" id="menu-panel"></div>
        </div>
      </div>
    `;

    this.bindNavEvents();
    const panel = document.getElementById('menu-panel')!;
    switch (this.currentScreen) {
      case 'MainMenu':
      case 'Pause':
        this.renderOverviewPanel(panel);
        break;
      case 'Vehicles':
        this.renderVehiclesPanel(panel);
        break;
      case 'Garage':
        this.renderGaragePanel(panel);
        break;
      case 'Map':
        this.renderMapPanel(panel);
        break;
      case 'Modes':
        this.renderModesPanel(panel);
        break;
      case 'Settings':
        this.renderSettingsPanel(panel);
        break;
    }
  }

  private bindNavEvents(): void {
    document.getElementById('btn-drive-now')?.addEventListener('click', () => {
      this.actions.onResumeOrStart();
    });
    document.getElementById('nav-continue')?.addEventListener('click', () => {
      this.actions.onResumeOrStart();
    });
    document.getElementById('nav-vehicles')?.addEventListener('click', () => {
      this.setScreen('Vehicles');
    });
    document.getElementById('nav-garage')?.addEventListener('click', () => {
      this.setScreen('Garage');
    });
    document.getElementById('nav-map')?.addEventListener('click', () => {
      this.setScreen('Map');
    });
    document.getElementById('nav-modes')?.addEventListener('click', () => {
      this.setScreen('Modes');
    });
    document.getElementById('nav-settings')?.addEventListener('click', () => {
      this.setScreen('Settings');
    });
    document.getElementById('nav-save')?.addEventListener('click', () => {
      this.actions.onManualSave();
      this.showToast('Game Saved Locally');
      this.render();
    });
  }

  private renderOverviewPanel(panel: HTMLElement): void {
    const spec = getVehicleById(this.saveData.selectedVehicleId);
    const upg = this.saveData.upgrades[spec.id];
    const cust = this.saveData.customizations[spec.id];
    const eff = computeEffectiveSpec(spec, upg, cust);

    panel.innerHTML = `
      <div class="panel-title">Current Session Overview</div>
      <div style="display:grid; grid-template-columns: 1fr 1fr; gap:16px; margin-bottom:20px;">
        <div class="vehicle-card">
          <div style="font-size:12px; color:var(--text-dim);">ACTIVE VEHICLE</div>
          <div style="font-size:20px; font-weight:800; margin:4px 0;">${eff.brand} ${eff.name}</div>
          <div style="font-size:12px; color:var(--accent);">${eff.category} • ${eff.fuelType} • ${eff.drivetrain}</div>
          <div class="spec-row"><span>Power</span><span>${eff.horsepower} HP / ${eff.torqueNm} Nm</span></div>
          <div class="spec-row"><span>Top Speed</span><span>${eff.topSpeedKmh} km/h</span></div>
          <div class="spec-row"><span>Weight</span><span>${eff.massKg} kg</span></div>
        </div>
        <div class="vehicle-card">
          <div style="font-size:12px; color:var(--text-dim);">CAREER & TELEMETRY</div>
          <div class="spec-row"><span>Game Mode</span><span>${this.saveData.gameMode}</span></div>
          <div class="spec-row"><span>Driving Physics</span><span>${this.saveData.settings.controls.drivingMode} (${this.saveData.settings.controls.transmission})</span></div>
          <div class="spec-row"><span>Total Distance</span><span>${this.saveData.stats.totalDistanceKm.toFixed(1)} km</span></div>
          <div class="spec-row"><span>Top Speed Reached</span><span>${Math.round(this.saveData.stats.topSpeedReachedKmh)} km/h</span></div>
          <div class="spec-row"><span>Graphics Preset</span><span>${this.saveData.settings.graphics.preset}</span></div>
        </div>
      </div>
      <div class="panel-title">Driving Controls Quick Reference</div>
      <div style="display:grid; grid-template-columns: repeat(3, 1fr); gap:10px; font-size:12px; color:var(--text-dim);">
        <div><strong style="color:#fff;">W / ↑</strong> Accelerate</div>
        <div><strong style="color:#fff;">S / ↓</strong> Brake / Reverse</div>
        <div><strong style="color:#fff;">A / D or ← / →</strong> Steer</div>
        <div><strong style="color:#fff;">Space</strong> Handbrake</div>
        <div><strong style="color:#fff;">N / Z</strong> Shift Up / Down (Manual)</div>
        <div><strong style="color:#fff;">Shift</strong> Clutch (Manual)</div>
        <div><strong style="color:#fff;">C / V</strong> Switch Camera (7 Views)</div>
        <div><strong style="color:#fff;">I</strong> Engine Start / Stop</div>
        <div><strong style="color:#fff;">L / K</strong> Headlights / High Beam</div>
        <div><strong style="color:#fff;">Q / E / X</strong> Left / Right / Hazard</div>
        <div><strong style="color:#fff;">P</strong> Windshield Wipers</div>
        <div><strong style="color:#fff;">G</strong> Horn &nbsp;|&nbsp; <strong style="color:#fff;">U</strong> Cruise Control</div>
        <div><strong style="color:#fff;">F</strong> Refuel / Charge / Garage</div>
        <div><strong style="color:#fff;">M</strong> World Map &nbsp;|&nbsp; <strong style="color:#fff;">R</strong> Recover Car</div>
        <div><strong style="color:#fff;">H</strong> Toggle Minimal/Detailed HUD</div>
      </div>
    `;
  }

  private renderVehiclesPanel(panel: HTMLElement): void {
    const categories: Array<VehicleCategory | 'All'> = [
      'All',
      'Hatchback',
      'Sedan',
      'SUV',
      'Luxury',
      'Sports',
      'Supercar',
      'Electric',
      'Off-Road',
    ];

    const filtered =
      this.vehicleFilter === 'All'
        ? VEHICLE_CATALOG
        : VEHICLE_CATALOG.filter((v) => v.category === this.vehicleFilter);

    panel.innerHTML = `
      <div class="panel-title">Select Vehicle (${filtered.length} Available)</div>
      <div class="tabs">
        ${categories
          .map(
            (c) =>
              `<button class="tab-btn ${this.vehicleFilter === c ? 'active' : ''}" data-cat="${c}">${c}</button>`
          )
          .join('')}
      </div>
      <div class="vehicle-grid">
        ${filtered
          .map((v) => {
            const eff = computeEffectiveSpec(
              v,
              this.saveData.upgrades[v.id],
              this.saveData.customizations[v.id]
            );
            const selected = v.id === this.saveData.selectedVehicleId;
            return `
              <div class="vehicle-card ${selected ? 'selected' : ''}" data-vid="${v.id}">
                <div class="vehicle-card-top">
                  <strong>${v.brand} ${v.name}</strong>
                  <span class="badge">${v.category}</span>
                </div>
                <div style="font-size:11px; color:var(--text-dim); margin-bottom:8px;">
                  ${v.engineDescription} (${v.fuelType})
                </div>
                <div class="spec-row"><span>Power</span><span>${eff.horsepower} HP</span></div>
                <div class="spec-row"><span>Torque</span><span>${eff.torqueNm} Nm</span></div>
                <div class="spec-row"><span>Drivetrain</span><span>${v.drivetrain}</span></div>
                <div class="spec-row"><span>Top Speed</span><span>${eff.topSpeedKmh} km/h</span></div>
                <div class="spec-row"><span>0–100 km/h</span><span>${v.accel0To100Sec}s</span></div>
              </div>
            `;
          })
          .join('')}
      </div>
    `;

    panel.querySelectorAll('[data-cat]').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.vehicleFilter = btn.getAttribute('data-cat') as VehicleCategory | 'All';
        this.renderVehiclesPanel(panel);
      });
    });

    panel.querySelectorAll('[data-vid]').forEach((card) => {
      card.addEventListener('click', () => {
        const vid = card.getAttribute('data-vid')!;
        this.actions.onSelectVehicle(vid);
        this.render();
      });
    });
  }

  private renderGaragePanel(panel: HTMLElement): void {
    const spec = getVehicleById(this.saveData.selectedVehicleId);
    const custom = { ...this.saveData.customizations[spec.id] };
    const upg = { ...this.saveData.upgrades[spec.id] };
    const eff = computeEffectiveSpec(spec, upg, custom);

    panel.innerHTML = `
      <div class="panel-title">Garage & Customization — ${spec.brand} ${spec.name} (${eff.horsepower} HP | ${eff.massKg} kg)</div>
      <div class="tabs">
        ${(['Exterior', 'Performance', 'Interior', 'Service'] as const)
          .map(
            (t) =>
              `<button class="tab-btn ${this.garageTab === t ? 'active' : ''}" data-gtab="${t}">${t}</button>`
          )
          .join('')}
      </div>
      <div id="garage-body"></div>
    `;

    panel.querySelectorAll('[data-gtab]').forEach((b) => {
      b.addEventListener('click', () => {
        this.garageTab = b.getAttribute('data-gtab') as typeof this.garageTab;
        this.renderGaragePanel(panel);
      });
    });

    const body = document.getElementById('garage-body')!;
    if (this.garageTab === 'Exterior') {
      body.innerHTML = `
        <div class="control-group"><label>Body Paint</label><input type="color" id="c-color" value="${custom.bodyColor}"></div>
        <div class="control-group"><label>Paint Finish</label>
          <select id="c-finish">
            ${['Gloss', 'Metallic', 'Matte'].map((o) => `<option ${custom.finish === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Alloy Wheels</label>
          <select id="c-alloy">
            ${['Standard', 'Sport5', 'Mesh', 'Aero', 'OffRoadBeadlock'].map((o) => `<option ${custom.alloyStyle === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Alloy Color</label><input type="color" id="c-alloy-col" value="${custom.alloyColor}"></div>
        <div class="control-group"><label>Tire Compound</label>
          <select id="c-tire">
            ${['AllSeason', 'Sport', 'SemiSlick', 'OffRoad'].map((o) => `<option ${custom.tireType === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Window Tint (${Math.round(custom.windowTint * 100)}%)</label>
          <input type="range" id="c-tint" min="0" max="0.85" step="0.05" value="${custom.windowTint}">
        </div>
        <div class="control-group"><label>Spoiler</label>
          <select id="c-spoiler">
            ${['None', 'Lip', 'GTWing', 'Ducktail'].map((o) => `<option ${custom.spoiler === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Bumper</label>
          <select id="c-bumper">
            ${['Stock', 'Sport', 'OffRoadBar'].map((o) => `<option ${custom.bumper === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Body Kit</label>
          <select id="c-kit">
            ${['Stock', 'Street', 'Widebody'].map((o) => `<option ${custom.bodyKit === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Headlights</label>
          <select id="c-hl">
            ${['White', 'HIDBlue', 'YellowRally'].map((o) => `<option ${custom.headlightTint === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Taillights</label>
          <select id="c-tl">
            ${['Red', 'Smoked', 'Sequential'].map((o) => `<option ${custom.taillightStyle === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Decals</label>
          <select id="c-decal">
            ${['None', 'RacingStripes', 'SideStripe'].map((o) => `<option ${custom.decal === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Number Plate</label>
          <input type="text" id="c-plate" maxlength="14" value="${custom.numberPlate}">
        </div>
        <div class="control-group"><label>Suspension Ride Height (${(custom.rideHeightOffset * 100).toFixed(0)} cm)</label>
          <input type="range" id="c-height" min="-0.06" max="0.10" step="0.01" value="${custom.rideHeightOffset}">
        </div>
      `;

      const applyExt = () => {
        custom.bodyColor = (document.getElementById('c-color') as HTMLInputElement).value;
        custom.finish = (document.getElementById('c-finish') as HTMLSelectElement).value as VehicleCustomization['finish'];
        custom.alloyStyle = (document.getElementById('c-alloy') as HTMLSelectElement).value as VehicleCustomization['alloyStyle'];
        custom.alloyColor = (document.getElementById('c-alloy-col') as HTMLInputElement).value;
        custom.tireType = (document.getElementById('c-tire') as HTMLSelectElement).value as VehicleCustomization['tireType'];
        custom.windowTint = parseFloat((document.getElementById('c-tint') as HTMLInputElement).value);
        custom.spoiler = (document.getElementById('c-spoiler') as HTMLSelectElement).value as VehicleCustomization['spoiler'];
        custom.bumper = (document.getElementById('c-bumper') as HTMLSelectElement).value as VehicleCustomization['bumper'];
        custom.bodyKit = (document.getElementById('c-kit') as HTMLSelectElement).value as VehicleCustomization['bodyKit'];
        custom.headlightTint = (document.getElementById('c-hl') as HTMLSelectElement).value as VehicleCustomization['headlightTint'];
        custom.taillightStyle = (document.getElementById('c-tl') as HTMLSelectElement).value as VehicleCustomization['taillightStyle'];
        custom.decal = (document.getElementById('c-decal') as HTMLSelectElement).value as VehicleCustomization['decal'];
        custom.numberPlate = (document.getElementById('c-plate') as HTMLInputElement).value;
        custom.rideHeightOffset = parseFloat((document.getElementById('c-height') as HTMLInputElement).value);
        this.actions.onUpdateCustomization(spec.id, custom);
      };
      body.querySelectorAll('input, select').forEach((el) => el.addEventListener('change', applyExt));
    } else if (this.garageTab === 'Performance') {
      body.innerHTML = `
        <div class="control-group"><label>ECU Remap</label>
          <select id="u-ecu">
            ${[0, 1, 2, 3].map((s) => `<option value="${s}" ${upg.ecuStage === s ? 'selected' : ''}>${s === 0 ? 'Stock' : 'Stage ' + s}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Forced Induction</label>
          <select id="u-fi" ${spec.fuelType === 'Electric' ? 'disabled' : ''}>
            ${['None', 'Turbo', 'TwinTurbo', 'Supercharger'].map((o) => `<option ${upg.forcedInduction === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Transmission</label>
          <select id="u-trans">
            ${[0, 1, 2].map((s) => `<option value="${s}" ${upg.transmissionLevel === s ? 'selected' : ''}>${s === 0 ? 'Stock' : s === 1 ? 'Sport' : 'Sequential Race'}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Brakes</label>
          <select id="u-brake">
            ${[0, 1, 2].map((s) => `<option value="${s}" ${upg.brakeLevel === s ? 'selected' : ''}>${s === 0 ? 'Stock' : s === 1 ? 'Sport Ventilated' : 'Carbon Ceramic'}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Suspension</label>
          <select id="u-susp">
            ${[0, 1, 2].map((s) => `<option value="${s}" ${upg.suspensionLevel === s ? 'selected' : ''}>${s === 0 ? 'Stock' : s === 1 ? 'Sport Coilovers' : 'Race Track'}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Exhaust System</label>
          <select id="u-exh" ${spec.fuelType === 'Electric' ? 'disabled' : ''}>
            ${[0, 1, 2].map((s) => `<option value="${s}" ${upg.exhaustLevel === s ? 'selected' : ''}>${s === 0 ? 'Stock' : s === 1 ? 'Sport Muffler' : 'Titanium Straight Pipe'}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Weight Reduction</label>
          <select id="u-weight">
            ${[0, 1, 2].map((s) => `<option value="${s}" ${upg.weightReductionLevel === s ? 'selected' : ''}>${s === 0 ? 'Stock' : s === 1 ? 'Stage 1 (-6.5%)' : 'Stage 2 (-13%)'}</option>`).join('')}
          </select>
        </div>
      `;

      const applyUpg = () => {
        upg.ecuStage = parseInt((document.getElementById('u-ecu') as HTMLSelectElement).value, 10) as 0 | 1 | 2 | 3;
        upg.forcedInduction = (document.getElementById('u-fi') as HTMLSelectElement).value as VehicleUpgrades['forcedInduction'];
        upg.transmissionLevel = parseInt((document.getElementById('u-trans') as HTMLSelectElement).value, 10) as 0 | 1 | 2;
        upg.brakeLevel = parseInt((document.getElementById('u-brake') as HTMLSelectElement).value, 10) as 0 | 1 | 2;
        upg.suspensionLevel = parseInt((document.getElementById('u-susp') as HTMLSelectElement).value, 10) as 0 | 1 | 2;
        upg.exhaustLevel = parseInt((document.getElementById('u-exh') as HTMLSelectElement).value, 10) as 0 | 1 | 2;
        upg.weightReductionLevel = parseInt((document.getElementById('u-weight') as HTMLSelectElement).value, 10) as 0 | 1 | 2;
        this.actions.onUpdateUpgrades(spec.id, upg);
        this.renderGaragePanel(panel);
      };
      body.querySelectorAll('select').forEach((el) => el.addEventListener('change', applyUpg));
    } else if (this.garageTab === 'Interior') {
      body.innerHTML = `
        <div class="control-group"><label>Seat Upholstery Color</label><input type="color" id="i-seat" value="${custom.seatColor}"></div>
        <div class="control-group"><label>Dashboard Material</label>
          <select id="i-dash">
            ${['SoftTouch', 'CarbonFiber', 'WoodTrim', 'Alcantara'].map((o) => `<option ${custom.dashboardMaterial === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Steering Wheel Design</label>
          <select id="i-sw">
            ${['Standard', 'SportFlatBottom', 'Racing', 'LuxuryWood'].map((o) => `<option ${custom.steeringWheelStyle === o ? 'selected' : ''}>${o}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Interior Ambient Lighting</label><input type="color" id="i-amb" value="${custom.ambientLightColor}"></div>
      `;

      const applyInt = () => {
        custom.seatColor = (document.getElementById('i-seat') as HTMLInputElement).value;
        custom.dashboardMaterial = (document.getElementById('i-dash') as HTMLSelectElement).value as VehicleCustomization['dashboardMaterial'];
        custom.steeringWheelStyle = (document.getElementById('i-sw') as HTMLSelectElement).value as VehicleCustomization['steeringWheelStyle'];
        custom.ambientLightColor = (document.getElementById('i-amb') as HTMLInputElement).value;
        this.actions.onUpdateCustomization(spec.id, custom);
      };
      body.querySelectorAll('input, select').forEach((el) => el.addEventListener('change', applyInt));
    } else {
      const vs = this.saveData.vehicleStates[spec.id];
      body.innerHTML = `
        <div class="spec-row"><span>Odometer</span><span>${vs.odometerKm.toFixed(1)} km</span></div>
        <div class="spec-row"><span>${spec.fuelType === 'Electric' ? 'Battery Charge' : 'Fuel Level'}</span><span>${Math.round(vs.fuelOrBatteryPct)}%</span></div>
        <div class="spec-row"><span>Tire Condition</span><span>${Math.round(vs.tireWearPct)}%</span></div>
        <div class="spec-row"><span>Body & Mechanical Damage</span><span>${Math.round(vs.damagePct)}%</span></div>
        <div class="spec-row"><span>Dirt Level</span><span>${Math.round(vs.dirtPct)}%</span></div>
        <div style="display:flex; gap:12px; margin-top:20px;">
          <button class="btn btn-primary" id="srv-repair">🔧 Full Repair & New Tires</button>
          <button class="btn" id="srv-wash">🚿 Car Wash</button>
          <button class="btn" id="srv-refuel">${spec.fuelType === 'Electric' ? '⚡ Recharge 100%' : '⛽ Refuel 100%'}</button>
        </div>
      `;
      document.getElementById('srv-repair')?.addEventListener('click', () => {
        this.actions.onRepairVehicle();
        this.renderGaragePanel(panel);
      });
      document.getElementById('srv-wash')?.addEventListener('click', () => {
        this.actions.onWashVehicle();
        this.renderGaragePanel(panel);
      });
      document.getElementById('srv-refuel')?.addEventListener('click', () => {
        this.actions.onRefuelVehicle();
        this.renderGaragePanel(panel);
      });
    }
  }

  private renderMapPanel(panel: HTMLElement): void {
    panel.innerHTML = `
      <div class="panel-title">World Map & GPS Navigation</div>
      <div style="display:grid; grid-template-columns: 1fr 280px; gap:16px;">
        <div>
          <canvas id="world-map-canvas" width="520" height="420" style="width:100%; border-radius:10px; border:1px solid var(--border-glass); background:#0b1120;"></canvas>
        </div>
        <div style="display:flex; flex-direction:column; gap:8px; max-height:420px; overflow-y:auto;">
          <button class="btn" id="wp-clear">Clear GPS Waypoint</button>
          ${LANDMARKS.map(
            (lm) => `
            <div class="vehicle-card" style="padding:10px;">
              <div style="font-weight:700; font-size:13px;">${lm.name}</div>
              <div style="font-size:11px; color:var(--text-dim); margin:2px 0 6px;">${lm.biome} • (${lm.x}, ${lm.z})</div>
              <div style="display:flex; gap:6px;">
                <button class="tab-btn" data-wp="${lm.id}">Set GPS</button>
                <button class="tab-btn" data-tp="${lm.id}">Fast Travel</button>
              </div>
            </div>
          `
          ).join('')}
        </div>
      </div>
    `;

    this.drawWorldMapCanvas();
    document.getElementById('wp-clear')?.addEventListener('click', () => {
      this.activeWaypoint = null;
      this.actions.onSetWaypoint(null);
      this.drawWorldMapCanvas();
    });
    panel.querySelectorAll('[data-wp]').forEach((b) => {
      b.addEventListener('click', () => {
        const lm = LANDMARKS.find((l) => l.id === b.getAttribute('data-wp')) || null;
        this.activeWaypoint = lm;
        this.actions.onSetWaypoint(lm);
        this.drawWorldMapCanvas();
      });
    });
    panel.querySelectorAll('[data-tp]').forEach((b) => {
      b.addEventListener('click', () => {
        const lm = LANDMARKS.find((l) => l.id === b.getAttribute('data-tp'));
        if (lm) {
          this.actions.onTeleport(lm.x, lm.z);
          this.actions.onResumeOrStart();
        }
      });
    });
  }

  private drawWorldMapCanvas(): void {
    const canvas = document.getElementById('world-map-canvas') as HTMLCanvasElement | null;
    if (!canvas) return;
    const ctx = canvas.getContext('2d')!;
    const w = canvas.width;
    const h = canvas.height;
    const scale = 0.42; // 1m = 0.42px -> covers ~1200m x 1000m
    const cx = w / 2;
    const cy = h / 2;

    ctx.fillStyle = '#0b1322';
    ctx.fillRect(0, 0, w, h);

    // Coastal ocean region
    ctx.fillStyle = 'rgba(2, 132, 199, 0.28)';
    ctx.fillRect(cx + 300 * scale, 0, w, h);

    // Road Grid
    ctx.strokeStyle = '#334155';
    ctx.lineWidth = 3;
    for (let k = -4; k <= 4; k++) {
      const gx = cx + k * CHUNK_SIZE * scale;
      const gz = cy + k * CHUNK_SIZE * scale;
      ctx.beginPath();
      ctx.moveTo(gx, 0);
      ctx.lineTo(gx, h);
      ctx.moveTo(0, gz);
      ctx.lineTo(w, gz);
      ctx.stroke();
    }

    // Highways highlighted
    ctx.strokeStyle = '#64748b';
    ctx.lineWidth = 5;
    ctx.beginPath();
    ctx.moveTo(cx, 0);
    ctx.lineTo(cx, h);
    ctx.moveTo(0, cy);
    ctx.lineTo(w, cy);
    ctx.stroke();

    // Landmarks
    for (const lm of LANDMARKS) {
      const lx = cx + lm.x * scale;
      const lz = cy + lm.z * scale;
      ctx.fillStyle = this.activeWaypoint?.id === lm.id ? '#f59e0b' : '#38bdf8';
      ctx.beginPath();
      ctx.arc(lx, lz, 4.5, 0, Math.PI * 2);
      ctx.fill();
    }

    // Player
    const px = cx + this.saveData.playerPosition.x * scale;
    const pz = cy + this.saveData.playerPosition.z * scale;
    ctx.fillStyle = '#22c55e';
    ctx.beginPath();
    ctx.arc(px, pz, 6, 0, Math.PI * 2);
    ctx.fill();
  }

  private renderModesPanel(panel: HTMLElement): void {
    const modes: Array<{ id: GameModeType; title: string; desc: string }> = [
      { id: 'FreeRoam', title: 'Free Roam', desc: 'Drive anywhere across cities, highways, villages & mountains.' },
      { id: 'Realistic', title: 'Realistic Driving', desc: 'Fuel/EV consumption, damage, tire wear & strict simulation.' },
      { id: 'Highway', title: 'Highway Driving', desc: 'Start on the 4-lane expressway near the toll plaza.' },
      { id: 'OffRoad', title: 'Off-Road Driving', desc: 'Mountain trails, dirt, gravel & steep terrain.' },
      { id: 'TestDrive', title: 'Test Drive', desc: 'Evaluate any vehicle with zero restrictions.' },
      { id: 'Racing', title: 'Circuit Racing', desc: 'Timed 7-checkpoint city & highway circuit.' },
      { id: 'Parking', title: 'Parking Challenge', desc: 'Precision maneuvering into the marked parking bay.' },
      { id: 'Sandbox', title: 'Sandbox Mode', desc: 'Unrestricted access to all cars, upgrades, weather & time.' },
    ];

    panel.innerHTML = `
      <div class="panel-title">Select Game Mode</div>
      <div class="vehicle-grid">
        ${modes
          .map(
            (m) => `
          <div class="vehicle-card ${this.saveData.gameMode === m.id ? 'selected' : ''}" data-mode="${m.id}">
            <div style="font-weight:700; margin-bottom:6px;">${m.title}</div>
            <div style="font-size:12px; color:var(--text-dim);">${m.desc}</div>
          </div>
        `
          )
          .join('')}
      </div>
    `;

    panel.querySelectorAll('[data-mode]').forEach((card) => {
      card.addEventListener('click', () => {
        const mode = card.getAttribute('data-mode') as GameModeType;
        this.actions.onSetMode(mode);
        this.actions.onResumeOrStart();
      });
    });
  }

  private renderSettingsPanel(panel: HTMLElement): void {
    const s = this.saveData.settings;
    panel.innerHTML = `
      <div class="panel-title">Settings & Environment</div>
      <div class="tabs">
        ${(['Graphics', 'Controls', 'Realism', 'WeatherTime', 'Audio'] as const)
          .map(
            (t) =>
              `<button class="tab-btn ${this.settingsTab === t ? 'active' : ''}" data-stab="${t}">${t}</button>`
          )
          .join('')}
      </div>
      <div id="settings-body"></div>
    `;
    panel.querySelectorAll('[data-stab]').forEach((b) => {
      b.addEventListener('click', () => {
        this.settingsTab = b.getAttribute('data-stab') as typeof this.settingsTab;
        this.renderSettingsPanel(panel);
      });
    });

    const body = document.getElementById('settings-body')!;
    if (this.settingsTab === 'Graphics') {
      body.innerHTML = `
        <div class="control-group"><label>Graphics Preset (GTX 1650 Optimized)</label>
          <select id="g-preset">
            ${(['VeryLow', 'Low', 'Medium', 'High', 'Ultra', 'Custom'] as GraphicsPreset[]).map((p) => `<option ${s.graphics.preset === p ? 'selected' : ''}>${p}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Render Scale (${Math.round(s.graphics.renderScale * 100)}%)</label>
          <input type="range" id="g-scale" min="0.5" max="1.25" step="0.05" value="${s.graphics.renderScale}">
        </div>
        <div class="control-group"><label>Shadows</label><input type="checkbox" id="g-shad" ${s.graphics.shadowsEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>Mirror Quality (Interior)</label>
          <select id="g-mir">
            ${['Off', 'Low', 'Medium', 'High'].map((m) => `<option ${s.graphics.mirrorQuality === m ? 'selected' : ''}>${m}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Draw Distance (${s.graphics.drawDistance}m)</label>
          <input type="range" id="g-dist" min="180" max="600" step="20" value="${s.graphics.drawDistance}">
        </div>
        <div class="control-group"><label>Traffic Density (${Math.round(s.graphics.trafficDensity * 100)}%)</label>
          <input type="range" id="g-traf" min="0" max="1" step="0.1" value="${s.graphics.trafficDensity}">
        </div>
      `;

      document.getElementById('g-preset')?.addEventListener('change', (e) => {
        const p = (e.target as HTMLSelectElement).value as GraphicsPreset;
        if (p !== 'Custom') {
          s.graphics = { ...GRAPHICS_PRESETS[p] };
        } else {
          s.graphics.preset = 'Custom';
        }
        this.actions.onUpdateSettings(s);
        this.renderSettingsPanel(panel);
      });
      const applyCustomG = () => {
        s.graphics.preset = 'Custom';
        s.graphics.renderScale = parseFloat((document.getElementById('g-scale') as HTMLInputElement).value);
        s.graphics.shadowsEnabled = (document.getElementById('g-shad') as HTMLInputElement).checked;
        s.graphics.mirrorQuality = (document.getElementById('g-mir') as HTMLSelectElement).value as GameSettings['graphics']['mirrorQuality'];
        s.graphics.drawDistance = parseInt((document.getElementById('g-dist') as HTMLInputElement).value, 10);
        s.graphics.trafficDensity = parseFloat((document.getElementById('g-traf') as HTMLInputElement).value);
        this.actions.onUpdateSettings(s);
      };
      ['g-scale', 'g-shad', 'g-mir', 'g-dist', 'g-traf'].forEach((id) => {
        document.getElementById(id)?.addEventListener('change', applyCustomG);
      });
    } else if (this.settingsTab === 'Controls') {
      body.innerHTML = `
        <div class="control-group"><label>Driving Physics Mode</label>
          <select id="ctrl-mode">
            ${['Arcade', 'Simulation', 'Hardcore'].map((m) => `<option ${s.controls.drivingMode === m ? 'selected' : ''}>${m}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Transmission</label>
          <select id="ctrl-trans">
            ${['Automatic', 'Manual'].map((m) => `<option ${s.controls.transmission === m ? 'selected' : ''}>${m}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>ABS</label><input type="checkbox" id="ctrl-abs" ${s.controls.absEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>Traction Control (TCS)</label><input type="checkbox" id="ctrl-tcs" ${s.controls.tcsEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>Stability Control (ESC)</label><input type="checkbox" id="ctrl-esc" ${s.controls.escEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>Steering Sensitivity (${s.controls.steeringSensitivity.toFixed(1)})</label>
          <input type="range" id="ctrl-sens" min="0.4" max="2.0" step="0.1" value="${s.controls.steeringSensitivity}">
        </div>
        <div class="control-group"><label>Gamepad Deadzone (${s.controls.gamepadDeadzone.toFixed(2)})</label>
          <input type="range" id="ctrl-dz" min="0.02" max="0.35" step="0.01" value="${s.controls.gamepadDeadzone}">
        </div>
        <div class="control-group"><label>Controller Vibration</label><input type="checkbox" id="ctrl-vib" ${s.controls.vibrationEnabled ? 'checked' : ''}></div>
      `;
      const applyCtrl = () => {
        s.controls.drivingMode = (document.getElementById('ctrl-mode') as HTMLSelectElement).value as GameSettings['controls']['drivingMode'];
        s.controls.transmission = (document.getElementById('ctrl-trans') as HTMLSelectElement).value as GameSettings['controls']['transmission'];
        s.controls.absEnabled = (document.getElementById('ctrl-abs') as HTMLInputElement).checked;
        s.controls.tcsEnabled = (document.getElementById('ctrl-tcs') as HTMLInputElement).checked;
        s.controls.escEnabled = (document.getElementById('ctrl-esc') as HTMLInputElement).checked;
        s.controls.steeringSensitivity = parseFloat((document.getElementById('ctrl-sens') as HTMLInputElement).value);
        s.controls.gamepadDeadzone = parseFloat((document.getElementById('ctrl-dz') as HTMLInputElement).value);
        s.controls.vibrationEnabled = (document.getElementById('ctrl-vib') as HTMLInputElement).checked;
        this.actions.onUpdateSettings(s);
      };
      body.querySelectorAll('input, select').forEach((el) => el.addEventListener('change', applyCtrl));
    } else if (this.settingsTab === 'Realism') {
      body.innerHTML = `
        <div class="control-group"><label>Fuel & EV Battery Consumption</label><input type="checkbox" id="r-fuel" ${s.ownership.realisticFuelConsumption ? 'checked' : ''}></div>
        <div class="control-group"><label>Realistic Vehicle Damage</label><input type="checkbox" id="r-dmg" ${s.ownership.realisticDamage ? 'checked' : ''}></div>
        <div class="control-group"><label>Tire Wear</label><input type="checkbox" id="r-tire" ${s.ownership.tireWearEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>AI Traffic Enabled</label><input type="checkbox" id="r-traf" ${s.ownership.trafficEnabled ? 'checked' : ''}></div>
        <div class="control-group"><label>HUD Style</label>
          <select id="r-hud">
            ${['Detailed', 'Minimal'].map((m) => `<option ${s.hudMode === m ? 'selected' : ''}>${m}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Speed Units</label>
          <select id="r-units">
            ${['KMH', 'MPH'].map((m) => `<option ${s.units === m ? 'selected' : ''}>${m}</option>`).join('')}
          </select>
        </div>
      `;
      const applyR = () => {
        s.ownership.realisticFuelConsumption = (document.getElementById('r-fuel') as HTMLInputElement).checked;
        s.ownership.realisticDamage = (document.getElementById('r-dmg') as HTMLInputElement).checked;
        s.ownership.tireWearEnabled = (document.getElementById('r-tire') as HTMLInputElement).checked;
        s.ownership.trafficEnabled = (document.getElementById('r-traf') as HTMLInputElement).checked;
        s.hudMode = (document.getElementById('r-hud') as HTMLSelectElement).value as GameSettings['hudMode'];
        s.units = (document.getElementById('r-units') as HTMLSelectElement).value as GameSettings['units'];
        this.actions.onUpdateSettings(s);
      };
      body.querySelectorAll('input, select').forEach((el) => el.addEventListener('change', applyR));
    } else if (this.settingsTab === 'WeatherTime') {
      body.innerHTML = `
        <div class="control-group"><label>Weather Condition</label>
          <select id="w-type">
            ${(['Clear', 'Cloudy', 'Rain', 'HeavyRain', 'Thunderstorm', 'Fog'] as WeatherType[]).map((w) => `<option ${this.saveData.weather === w ? 'selected' : ''}>${w}</option>`).join('')}
          </select>
        </div>
        <div class="control-group"><label>Time Preset</label>
          <div style="display:flex; gap:6px;">
            ${(['Sunrise', 'Day', 'Sunset', 'Night'] as TimePreset[]).map((p) => `<button class="tab-btn" data-tp="${p}">${p}</button>`).join('')}
          </div>
        </div>
        <div class="control-group"><label>Time of Day (${Math.floor(this.saveData.timeOfDay)}:00)</label>
          <input type="range" id="w-time" min="0" max="23.9" step="0.25" value="${this.saveData.timeOfDay}">
        </div>
      `;
      document.getElementById('w-type')?.addEventListener('change', (e) => {
        this.actions.onSetWeather((e.target as HTMLSelectElement).value as WeatherType);
      });
      document.getElementById('w-time')?.addEventListener('input', (e) => {
        this.actions.onSetTimeOfDay(parseFloat((e.target as HTMLInputElement).value));
      });
      body.querySelectorAll('[data-tp]').forEach((b) => {
        b.addEventListener('click', () => {
          this.actions.onSetTimePreset(b.getAttribute('data-tp') as TimePreset);
          this.renderSettingsPanel(panel);
        });
      });
    } else {
      body.innerHTML = `
        <div class="control-group"><label>Mute All Audio</label><input type="checkbox" id="a-mute" ${s.audio.muted ? 'checked' : ''}></div>
        <div class="control-group"><label>Master Volume</label><input type="range" id="a-master" min="0" max="1" step="0.05" value="${s.audio.masterVolume}"></div>
        <div class="control-group"><label>Engine Volume</label><input type="range" id="a-eng" min="0" max="1" step="0.05" value="${s.audio.engineVolume}"></div>
        <div class="control-group"><label>Environment Volume</label><input type="range" id="a-env" min="0" max="1" step="0.05" value="${s.audio.environmentVolume}"></div>
        <div class="control-group"><label>Effects Volume</label><input type="range" id="a-fx" min="0" max="1" step="0.05" value="${s.audio.effectsVolume}"></div>
      `;
      const applyA = () => {
        s.audio.muted = (document.getElementById('a-mute') as HTMLInputElement).checked;
        s.audio.masterVolume = parseFloat((document.getElementById('a-master') as HTMLInputElement).value);
        s.audio.engineVolume = parseFloat((document.getElementById('a-eng') as HTMLInputElement).value);
        s.audio.environmentVolume = parseFloat((document.getElementById('a-env') as HTMLInputElement).value);
        s.audio.effectsVolume = parseFloat((document.getElementById('a-fx') as HTMLInputElement).value);
        this.actions.onUpdateSettings(s);
      };
      body.querySelectorAll('input').forEach((el) => el.addEventListener('change', applyA));
    }
  }

  private renderDrivingHud(): void {
    const isMinimal = this.saveData.settings.hudMode === 'Minimal';
    this.root.innerHTML = `
      <div class="hud-container">
        <div class="hud-top-left" style="${isMinimal ? 'display:none;' : ''}">
          <div class="minimap-box">
            <canvas id="minimap-canvas" width="196" height="196"></canvas>
          </div>
          <div class="gps-banner" id="hud-gps">Free Roam • City</div>
        </div>

        <div class="hud-top-right">
          <div class="perf-pill" id="hud-perf">60 FPS • ThirdPerson</div>
          <div class="gps-banner" id="hud-mode-obj" style="display:none;"></div>
        </div>

        <div class="hud-bottom-left" style="${isMinimal ? 'display:none;' : ''}">
          <div class="controls-hint">
            <b>WASD</b> Drive &nbsp;|&nbsp; <b>Space</b> Handbrake &nbsp;|&nbsp; <b>C</b> Camera &nbsp;|&nbsp; <b>L</b> Lights<br>
            <b>Q/E</b> Indicators &nbsp;|&nbsp; <b>P</b> Wipers &nbsp;|&nbsp; <b>I</b> Ignition &nbsp;|&nbsp; <b>M</b> Map &nbsp;|&nbsp; <b>Esc</b> Menu
          </div>
        </div>

        <div class="hud-bottom-right">
          <div class="speed-readout">
            <div>
              <span class="speed-val" id="hud-speed">0</span>
              <span style="font-size:13px; color:var(--text-dim); margin-left:4px;" id="hud-unit">KM/H</span>
            </div>
            <div class="gear-badge" id="hud-gear">1</div>
          </div>
          <div class="rpm-bar-bg"><div class="rpm-bar-fill" id="hud-rpm-bar" style="width:15%;"></div></div>
          <div style="display:flex; justify-content:space-between; font-size:11px; color:var(--text-dim);">
            <span id="hud-fuel">FUEL 100%</span>
            <span id="hud-dmg">DMG 0%</span>
          </div>
          <div class="hud-indicators" style="${isMinimal ? 'display:none;' : ''}">
            <span class="ind-pill" id="ind-left">◀</span>
            <span class="ind-pill" id="ind-right">▶</span>
            <span class="ind-pill" id="ind-hl">LIGHTS</span>
            <span class="ind-pill" id="ind-hb">PARK</span>
            <span class="ind-pill" id="ind-abs">ABS</span>
            <span class="ind-pill" id="ind-tcs">TCS</span>
          </div>
        </div>

        <div class="prompt-toast" id="hud-toast" style="display:none;"></div>
      </div>
    `;

    this.minimapCanvas = document.getElementById('minimap-canvas') as HTMLCanvasElement | null;
    this.minimapCtx = this.minimapCanvas ? this.minimapCanvas.getContext('2d') : null;
    this.hudRefs = {
      speed: document.getElementById('hud-speed'),
      unit: document.getElementById('hud-unit'),
      gear: document.getElementById('hud-gear'),
      rpmBar: document.getElementById('hud-rpm-bar'),
      fuel: document.getElementById('hud-fuel'),
      dmg: document.getElementById('hud-dmg'),
      gps: document.getElementById('hud-gps'),
      perf: document.getElementById('hud-perf'),
      modeObj: document.getElementById('hud-mode-obj'),
      toast: document.getElementById('hud-toast'),
      indLeft: document.getElementById('ind-left'),
      indRight: document.getElementById('ind-right'),
      indHl: document.getElementById('ind-hl'),
      indHb: document.getElementById('ind-hb'),
      indAbs: document.getElementById('ind-abs'),
      indTcs: document.getElementById('ind-tcs'),
    };
  }

  public updateHud(
    dt: number,
    state: VehiclePhysicsState,
    spec: VehicleSpec,
    cameraMode: CameraMode,
    fps: number,
    modeStatus: ModeStatus,
    traffic: Array<{ x: number; z: number; type: TrafficVehicleType }>,
    elapsedTime: number
  ): void {
    if (this.currentScreen !== 'Driving') return;

    if (this.toastTimer > 0) {
      this.toastTimer -= dt;
      if (this.toastTimer <= 0 && this.hudRefs.toast) {
        this.hudRefs.toast.style.display = 'none';
      }
    }

    const useMph = this.saveData.settings.units === 'MPH';
    const spd = useMph ? state.speedKmh * 0.621371 : state.speedKmh;
    if (this.hudRefs.speed) this.hudRefs.speed.textContent = `${Math.round(spd)}`;
    if (this.hudRefs.unit) this.hudRefs.unit.textContent = useMph ? 'MPH' : 'KM/H';
    if (this.hudRefs.gear) {
      this.hudRefs.gear.textContent =
        state.gear === -1 ? 'R' : state.gear === 0 ? 'N' : `${state.gear}`;
    }
    if (this.hudRefs.rpmBar) {
      const pct = Math.min(100, (state.rpm / Math.max(1, spec.maxRpm)) * 100);
      this.hudRefs.rpmBar.style.width = `${pct}%`;
    }
    if (this.hudRefs.fuel) {
      this.hudRefs.fuel.textContent = `${spec.fuelType === 'Electric' ? 'BAT' : 'FUEL'} ${Math.round(state.fuelOrBatteryPct)}%`;
    }
    if (this.hudRefs.dmg) {
      this.hudRefs.dmg.textContent = `DMG ${Math.round(state.damagePct)}%`;
    }
    if (this.hudRefs.perf) {
      this.hudRefs.perf.textContent = `${Math.round(fps)} FPS • ${cameraMode} • ${this.saveData.settings.controls.drivingMode}`;
    }
    if (this.hudRefs.modeObj) {
      this.hudRefs.modeObj.style.display = 'block';
      this.hudRefs.modeObj.textContent = modeStatus.objectiveText;
    }

    if (this.hudRefs.gps) {
      if (this.activeWaypoint) {
        const dist = Math.round(
          Math.hypot(
            this.activeWaypoint.x - state.position.x,
            this.activeWaypoint.z - state.position.z
          )
        );
        this.hudRefs.gps.textContent = `GPS → ${this.activeWaypoint.name} (${dist}m)`;
      } else {
        this.hudRefs.gps.textContent = `${state.biome} • ${state.surface}`;
      }
    }

    // Indicator pills
    const blinkOn = Math.floor(elapsedTime * 2.4) % 2 === 0;
    if (this.hudRefs.indLeft) {
      this.hudRefs.indLeft.className = `ind-pill ${(state.leftIndicator || state.hazardLights) && blinkOn ? 'on-green' : ''}`;
    }
    if (this.hudRefs.indRight) {
      this.hudRefs.indRight.className = `ind-pill ${(state.rightIndicator || state.hazardLights) && blinkOn ? 'on-green' : ''}`;
    }
    if (this.hudRefs.indHl) {
      this.hudRefs.indHl.className = `ind-pill ${state.headlightsOn ? (state.highBeamsOn ? 'on-blue' : 'on-green') : ''}`;
    }
    if (this.hudRefs.indHb) {
      this.hudRefs.indHb.className = `ind-pill ${state.handbrake ? 'on-red' : ''}`;
    }
    if (this.hudRefs.indAbs) {
      this.hudRefs.indAbs.className = `ind-pill ${state.absActive ? 'on-amber' : ''}`;
    }
    if (this.hudRefs.indTcs) {
      this.hudRefs.indTcs.className = `ind-pill ${state.tcsActive || state.escActive ? 'on-amber' : ''}`;
    }

    // Minimap Canvas
    if (this.minimapCtx) {
      this.drawMinimap(state, traffic);
    }
  }

  private drawMinimap(
    state: VehiclePhysicsState,
    traffic: Array<{ x: number; z: number; type: TrafficVehicleType }>
  ): void {
    const ctx = this.minimapCtx!;
    const size = 196;
    const half = size / 2;
    const zoom = 0.65;

    ctx.fillStyle = '#0b1120';
    ctx.fillRect(0, 0, size, size);

    ctx.save();
    ctx.translate(half, half);
    ctx.rotate(state.heading);

    // Draw road grid around player
    ctx.strokeStyle = '#334155';
    ctx.lineWidth = 8;
    const baseCx = Math.round(state.position.x / CHUNK_SIZE);
    const baseCz = Math.round(state.position.z / CHUNK_SIZE);
    for (let k = -2; k <= 2; k++) {
      const rx = ((baseCx + k) * CHUNK_SIZE - state.position.x) * zoom;
      const rz = ((baseCz + k) * CHUNK_SIZE - state.position.z) * zoom;
      ctx.beginPath();
      ctx.moveTo(rx, -220);
      ctx.lineTo(rx, 220);
      ctx.moveTo(-220, rz);
      ctx.lineTo(220, rz);
      ctx.stroke();
    }

    // Traffic dots
    ctx.fillStyle = '#f59e0b';
    for (const t of traffic) {
      const tx = (t.x - state.position.x) * zoom;
      const tz = (t.z - state.position.z) * zoom;
      ctx.fillRect(tx - 2, tz - 2, 4, 4);
    }

    // Landmarks & Waypoint
    for (const lm of LANDMARKS) {
      const lx = (lm.x - state.position.x) * zoom;
      const lz = (lm.z - state.position.z) * zoom;
      ctx.fillStyle = this.activeWaypoint?.id === lm.id ? '#22c55e' : '#38bdf8';
      ctx.beginPath();
      ctx.arc(lx, lz, this.activeWaypoint?.id === lm.id ? 5 : 3, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.restore();

    // Player arrow at center
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.moveTo(half, half - 8);
    ctx.lineTo(half - 6, half + 6);
    ctx.lineTo(half, half + 3);
    ctx.lineTo(half + 6, half + 6);
    ctx.closePath();
    ctx.fill();
  }
}
