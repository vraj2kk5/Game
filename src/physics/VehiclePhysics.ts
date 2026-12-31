import {
  ControlSettings,
  OwnershipSettings,
  SurfaceType,
  VehicleCustomization,
  VehiclePhysicsState,
  VehicleUpgrades,
  WeatherType,
} from '@/types/game';
import { EffectiveVehicleSpec } from '@/vehicles/VehicleCatalog';

export interface PhysicsInput {
  throttle: number; // 0..1
  brake: number; // 0..1
  steer: number; // -1..1 (left positive or negative: +1 = left, -1 = right)
  clutch: number; // 0..1 (1 = pressed/disengaged)
  handbrake: boolean;
  shiftUp: boolean;
  shiftDown: boolean;
  toggleEngine: boolean;
}

export interface WorldSurfaceSample {
  groundHeight: number;
  surface: SurfaceType;
  biome: VehiclePhysicsState['biome'];
  bump: number; // -0.15..+0.15
}

const SURFACE_GRIP: Record<SurfaceType, number> = {
  Asphalt: 1.0,
  WetAsphalt: 0.72,
  Concrete: 0.96,
  Dirt: 0.66,
  Gravel: 0.58,
  Grass: 0.52,
  Sand: 0.44,
  Mud: 0.34,
};

const SURFACE_ROLLING_RESISTANCE: Record<SurfaceType, number> = {
  Asphalt: 0.013,
  WetAsphalt: 0.016,
  Concrete: 0.014,
  Dirt: 0.035,
  Gravel: 0.045,
  Grass: 0.055,
  Sand: 0.085,
  Mud: 0.11,
};

export class VehiclePhysics {
  public state: VehiclePhysicsState;
  private spec: EffectiveVehicleSpec;
  private customization: VehicleCustomization;

  // Internal dynamic states
  private angularVelocityY = 0;
  private shiftTimer = 0;
  private shiftCooldown = 0;
  private targetGear = 1;
  private indicatorTimer = 0;
  private absPulseTimer = 0;
  private lastCruiseSpeed: number | null = null;

  constructor(
    spec: EffectiveVehicleSpec,
    customization: VehicleCustomization,
    initialPos = { x: 0, y: 0, z: 0, heading: 0 }
  ) {
    this.spec = spec;
    this.customization = customization;
    this.state = this.createInitialState(initialPos);
  }

  private createInitialState(pos: {
    x: number;
    y: number;
    z: number;
    heading: number;
  }): VehiclePhysicsState {
    return {
      position: { x: pos.x, y: pos.y, z: pos.z },
      velocity: { x: 0, y: 0, z: 0 },
      heading: pos.heading,
      pitch: 0,
      roll: 0,
      speedMs: 0,
      speedKmh: 0,
      rpm: this.spec.idleRpm,
      gear: 1,
      clutch: 0,
      throttle: 0,
      brake: 0,
      handbrake: false,
      steeringAngle: 0,
      steeringInput: 0,
      engineRunning: true,
      engineTempC: 88,
      fuelOrBatteryPct: 100,
      odometerKm: 0,
      tripKm: 0,
      tireWearPct: 100,
      damagePct: 0,
      dirtPct: 0,
      absActive: false,
      tcsActive: false,
      escActive: false,
      wheelSlip: 0,
      surface: 'Asphalt',
      biome: 'City',
      grounded: true,
      suspensionCompression: [0.35, 0.35, 0.35, 0.35],
      headlightsOn: false,
      highBeamsOn: false,
      leftIndicator: false,
      rightIndicator: false,
      hazardLights: false,
      wipersOn: false,
      hornActive: false,
      cruiseControlSpeedKmh: null,
    };
  }

  public updateSpec(
    spec: EffectiveVehicleSpec,
    customization: VehicleCustomization
  ): void {
    this.spec = spec;
    this.customization = customization;
  }

  public resetPosition(x: number, y: number, z: number, heading = 0): void {
    this.state.position = { x, y, z };
    this.state.velocity = { x: 0, y: 0, z: 0 };
    this.state.heading = heading;
    this.state.pitch = 0;
    this.state.roll = 0;
    this.state.speedMs = 0;
    this.state.speedKmh = 0;
    this.angularVelocityY = 0;
    this.state.rpm = this.spec.idleRpm;
    this.state.gear = 1;
  }

  /**
   * Computes normalized torque curve (0..1) for a given RPM.
   */
  public getTorqueCurveFactor(rpm: number): number {
    if (this.spec.fuelType === 'Electric') {
      // Instant flat torque up to ~55% maxRpm, then tapers smoothly
      const norm = rpm / this.spec.maxRpm;
      if (norm < 0.5) return 1.0;
      return Math.max(0.45, 1.0 - (norm - 0.5) * 1.1);
    }

    const norm = Math.max(0, Math.min(1, rpm / this.spec.maxRpm));
    if (this.spec.soundProfile === 'Inline4_Diesel') {
      // Strong low-end torque, tapers after 0.65
      if (norm < 0.25) return 0.6 + norm * 1.4;
      if (norm < 0.62) return 0.95 + Math.sin(((norm - 0.25) / 0.37) * Math.PI) * 0.05;
      return Math.max(0.4, 1.0 - (norm - 0.62) * 1.5);
    }

    // Standard / Turbo / High-revving Petrol curve
    const peak = this.spec.hasTurbo ? 0.58 : 0.72;
    if (norm < 0.15) return 0.52 + (norm / 0.15) * 0.2;
    if (norm < peak) {
      return 0.72 + ((norm - 0.15) / (peak - 0.15)) * 0.28;
    }
    return Math.max(0.55, 1.0 - ((norm - peak) / (1 - peak)) * 0.38);
  }

  public step(
    dt: number,
    input: PhysicsInput,
    surfaceSample: WorldSurfaceSample,
    controls: ControlSettings,
    ownership: OwnershipSettings,
    weather: WeatherType
  ): void {
    const clampedDt = Math.min(dt, 0.05);
    if (clampedDt <= 0) return;

    const s = this.state;
    s.surface = surfaceSample.surface;
    s.biome = surfaceSample.biome;

    // Handle engine start/stop
    if (input.toggleEngine) {
      s.engineRunning = !s.engineRunning;
      if (!s.engineRunning) {
        s.cruiseControlSpeedKmh = null;
      }
    }

    // Out of fuel / battery check
    if (ownership.realisticFuelConsumption && s.fuelOrBatteryPct <= 0) {
      s.engineRunning = false;
      s.fuelOrBatteryPct = 0;
    }

    // Cancel cruise control on brake or handbrake
    if (input.brake > 0.1 || input.handbrake) {
      s.cruiseControlSpeedKmh = null;
    }

    // Effective throttle (with cruise control)
    let throttle = s.engineRunning ? input.throttle : 0;
    if (
      s.engineRunning &&
      s.cruiseControlSpeedKmh !== null &&
      input.throttle < 0.05 &&
      input.brake < 0.05
    ) {
      const speedErr = s.cruiseControlSpeedKmh - s.speedKmh;
      throttle = Math.max(0, Math.min(0.65, speedErr * 0.06));
    }

    s.throttle = throttle;
    s.brake = input.brake;
    s.handbrake = input.handbrake;
    s.clutch = controls.transmission === 'Manual' ? input.clutch : 0;
    s.steeringInput = input.steer;

    // Mode modifiers
    const isArcade = controls.drivingMode === 'Arcade';
    const isHardcore = controls.drivingMode === 'Hardcore';
    const useAbs = isArcade || (controls.absEnabled && !isHardcore);
    const useTcs = isArcade || (controls.tcsEnabled && !isHardcore);
    const useEsc = isArcade || (controls.escEnabled && !isHardcore);

    // Local forward & right vectors (heading 0 = +Z or -Z? Let's use: heading=0 faces -Z, right=+X)
    const sinH = Math.sin(s.heading);
    const cosH = Math.cos(s.heading);
    // Forward unit vector: (-sinH, 0, -cosH) so heading=0 -> -Z, heading=+PI/2 -> -X (left turn)
    const fwdX = -sinH;
    const fwdZ = -cosH;
    const rightX = cosH;
    const rightZ = -sinH;

    const vFwd = s.velocity.x * fwdX + s.velocity.z * fwdZ;
    const vLat = s.velocity.x * rightX + s.velocity.z * rightZ;
    const speedMs = Math.hypot(s.velocity.x, s.velocity.z);
    s.speedMs = speedMs;
    s.speedKmh = speedMs * 3.6;

    // Steering angle with speed-sensitive reduction for stability
    const maxSteerRad = (this.spec.steeringMaxAngleDeg * Math.PI) / 180;
    const speedSteerFactor = isArcade
      ? 1 / (1 + speedMs * 0.042)
      : 1 / (1 + speedMs * 0.028);
    const targetSteer = input.steer * maxSteerRad * Math.max(0.24, speedSteerFactor);
    const steerRate = isArcade ? 9.0 : 6.5;
    s.steeringAngle += (targetSteer - s.steeringAngle) * Math.min(1, steerRate * clampedDt);

    // Transmission & Gear Shifting
    if (this.shiftCooldown > 0) {
      this.shiftCooldown = Math.max(0, this.shiftCooldown - clampedDt);
    }
    if (this.shiftTimer > 0) {
      this.shiftTimer = Math.max(0, this.shiftTimer - clampedDt);
      if (this.shiftTimer === 0) {
        s.gear = this.targetGear;
        this.shiftCooldown = 0.28;
      }
    }

    const numGears = this.spec.gearRatios.length;
    const wheelRadius = this.spec.dimensions.wheelRadius;
    const wheelRpm = (Math.abs(vFwd) / (2 * Math.PI * wheelRadius)) * 60;
    const currentRatio =
      s.gear === -1
        ? -this.spec.gearRatios[0] * 0.95
        : s.gear === 0
          ? 0
          : this.spec.gearRatios[Math.min(s.gear - 1, numGears - 1)];
    const currentCoupledRpm =
      s.gear === 0 ? this.spec.idleRpm : wheelRpm * Math.abs(currentRatio) * this.spec.finalDrive;

    if (controls.transmission === 'Manual') {
      if (input.shiftUp && s.gear < numGears && this.shiftTimer === 0) {
        this.targetGear = s.gear + 1;
        this.shiftTimer = this.spec.shiftTimeSec;
      } else if (input.shiftDown && s.gear > -1 && this.shiftTimer === 0) {
        this.targetGear = s.gear - 1;
        this.shiftTimer = this.spec.shiftTimeSec;
      }
    } else {
      // Automatic transmission logic
      if (s.gear === 0) s.gear = 1;
      if (s.gear > 0 && vFwd < 0.8 && input.brake > 0.3 && throttle < 0.05) {
        s.gear = -1;
      } else if (s.gear === -1 && vFwd > -0.8 && throttle > 0.1) {
        s.gear = 1;
      } else if (
        s.gear > 0 &&
        numGears > 1 &&
        this.shiftTimer === 0 &&
        this.shiftCooldown === 0
      ) {
        const upshiftRpm = this.spec.redlineRpm * (throttle > 0.7 ? 0.91 : 0.62);
        const downshiftRpm =
          this.spec.idleRpm + (this.spec.redlineRpm - this.spec.idleRpm) * 0.25;
        if (currentCoupledRpm > upshiftRpm && s.gear < numGears && vFwd > 2) {
          this.targetGear = s.gear + 1;
          this.shiftTimer = this.spec.shiftTimeSec;
        } else if (currentCoupledRpm < downshiftRpm && s.gear > 1) {
          this.targetGear = s.gear - 1;
          this.shiftTimer = this.spec.shiftTimeSec * 0.85;
        }
      }
    }

    // Current gear ratio
    const activeGearRatio =
      s.gear === -1
        ? -this.spec.gearRatios[0] * 0.95
        : s.gear === 0
          ? 0
          : this.spec.gearRatios[Math.min(s.gear - 1, numGears - 1)];

    // Wheel angular speed -> Engine RPM
    const coupledRpm =
      s.gear === 0
        ? this.spec.idleRpm
        : wheelRpm * Math.abs(activeGearRatio) * this.spec.finalDrive;

    const freeRevTarget =
      this.spec.idleRpm +
      throttle * (this.spec.redlineRpm - this.spec.idleRpm) * 0.98;

    if (!s.engineRunning) {
      s.rpm = Math.max(0, s.rpm - 2200 * clampedDt);
    } else if (this.shiftTimer > 0) {
      // ECU rev-matches toward the target gear's RPM during shift
      const nextRatio =
        this.targetGear <= 0
          ? this.spec.gearRatios[0]
          : this.spec.gearRatios[Math.min(this.targetGear - 1, numGears - 1)];
      const nextCoupled = Math.max(
        this.spec.idleRpm,
        wheelRpm * Math.abs(nextRatio) * this.spec.finalDrive
      );
      s.rpm += (nextCoupled - s.rpm) * Math.min(1, 10 * clampedDt);
    } else if (s.gear === 0 || s.clutch > 0.6) {
      const revRate = throttle > 0.05 ? 5500 : 3200;
      s.rpm += (freeRevTarget - s.rpm) * Math.min(1, (revRate / 1000) * clampedDt * 2.5);
    } else {
      const minDriveRpm =
        this.spec.fuelType === 'Electric' ? 0 : this.spec.idleRpm;
      const targetRpm = Math.max(minDriveRpm, coupledRpm + throttle * 220);
      s.rpm += (targetRpm - s.rpm) * Math.min(1, 14 * clampedDt);
    }
    s.rpm = Math.max(0, Math.min(this.spec.maxRpm, s.rpm));

    // Surface & Weather Grip Calculation
    let effectiveSurface: SurfaceType = surfaceSample.surface;
    if (
      effectiveSurface === 'Asphalt' &&
      (weather === 'Rain' || weather === 'HeavyRain' || weather === 'Thunderstorm')
    ) {
      effectiveSurface = 'WetAsphalt';
    }
    let surfaceGrip = SURFACE_GRIP[effectiveSurface];
    if (
      weather === 'HeavyRain' ||
      weather === 'Thunderstorm'
    ) {
      surfaceGrip *= 0.88;
    }

    // Off-road tire bonus on loose surfaces
    if (
      this.customization.tireType === 'OffRoad' &&
      (effectiveSurface === 'Dirt' ||
        effectiveSurface === 'Gravel' ||
        effectiveSurface === 'Mud' ||
        effectiveSurface === 'Sand' ||
        effectiveSurface === 'Grass')
    ) {
      surfaceGrip += 0.22;
    }

    // Tire wear & damage grip penalty
    const wearFactor = ownership.tireWearEnabled
      ? 0.72 + (s.tireWearPct / 100) * 0.28
      : 1.0;
    const damagePowerFactor = ownership.realisticDamage
      ? Math.max(0.45, 1 - (s.damagePct / 100) * 0.55)
      : 1.0;

    const totalGrip =
      this.spec.gripFactor *
      surfaceGrip *
      wearFactor *
      (isArcade ? 1.22 : isHardcore ? 0.92 : 1.0);

    // Longitudinal Drive Force
    let driveForce = 0;
    const clutchEngage = 1 - s.clutch;
    if (s.engineRunning && s.gear !== 0 && this.shiftTimer === 0) {
      const torqueFactor = this.getTorqueCurveFactor(s.rpm);
      const engineTorque = this.spec.torqueNm * torqueFactor * throttle * damagePowerFactor;
      const wheelTorque =
        engineTorque * Math.abs(activeGearRatio) * this.spec.finalDrive * 0.88 * clutchEngage;
      const rawDriveForce = wheelTorque / wheelRadius;
      driveForce = s.gear === -1 ? -rawDriveForce : rawDriveForce;

      // Speed limiter near top speed
      if (s.speedKmh > this.spec.topSpeedKmh) {
        driveForce *= Math.max(0, 1 - (s.speedKmh - this.spec.topSpeedKmh) / 15);
      }

      // Engine braking when off throttle
      if (throttle < 0.04 && Math.abs(vFwd) > 1.5 && this.spec.fuelType !== 'Electric') {
        const engBrake =
          -Math.sign(vFwd) *
          this.spec.massKg *
          (0.6 + Math.abs(activeGearRatio) * 0.25);
        driveForce += engBrake;
      } else if (
        this.spec.fuelType === 'Electric' &&
        throttle < 0.04 &&
        Math.abs(vFwd) > 1.0
      ) {
        // Regenerative braking for EVs
        driveForce += -Math.sign(vFwd) * this.spec.massKg * 1.1;
      }
    }

    // Traction Control (TCS)
    const maxTireLongForce = this.spec.massKg * 9.81 * totalGrip;
    s.tcsActive = false;
    if (Math.abs(driveForce) > maxTireLongForce) {
      if (useTcs) {
        driveForce = Math.sign(driveForce) * maxTireLongForce * 0.96;
        s.tcsActive = true;
      } else {
        // Wheelspin reduces effective forward traction
        driveForce = Math.sign(driveForce) * maxTireLongForce * 0.86;
      }
    }

    // Braking Force & ABS
    let brakeForce = 0;
    s.absActive = false;
    this.absPulseTimer += clampedDt * 28;
    const brakeInput =
      controls.transmission === 'Automatic' && s.gear === -1
        ? input.throttle > 0.05 && vFwd > 0.5
          ? input.throttle
          : input.brake > 0.05 && vFwd < -0.5
            ? 0
            : input.brake
        : input.brake;

    if (brakeInput > 0.02 && Math.abs(vFwd) > 0.1) {
      const maxBrakeForce = this.spec.massKg * 10.5 * this.spec.brakingPower;
      let desiredBrake = brakeInput * maxBrakeForce;
      if (desiredBrake > maxTireLongForce * 1.02) {
        if (useAbs) {
          const pulse = 0.9 + Math.sin(this.absPulseTimer) * 0.08;
          desiredBrake = maxTireLongForce * pulse;
          s.absActive = true;
        } else {
          desiredBrake = maxTireLongForce * 0.82; // Locked wheel slides further!
        }
      }
      brakeForce = -Math.sign(vFwd) * desiredBrake;
    }

    // Handbrake
    if (input.handbrake && Math.abs(vFwd) > 0.1) {
      brakeForce += -Math.sign(vFwd) * this.spec.massKg * 6.5;
    }

    // Aerodynamic Drag & Rolling Resistance
    const airDensity = 1.225;
    const frontalArea = this.spec.dimensions.width * this.spec.dimensions.height * 0.82;
    const aeroDrag =
      -0.5 * airDensity * this.spec.dragCoefficient * frontalArea * vFwd * Math.abs(vFwd);
    const rollingRes =
      -Math.sign(vFwd) *
      this.spec.massKg *
      9.81 *
      SURFACE_ROLLING_RESISTANCE[effectiveSurface];

    const totalLongForce =
      driveForce +
      brakeForce +
      aeroDrag +
      (Math.abs(vFwd) > 0.2 ? rollingRes : 0);

    const accelFwd = totalLongForce / this.spec.massKg;
    let newVFwd = vFwd + accelFwd * clampedDt;

    // Prevent creeping/reversing from pure brake force
    if (Math.abs(vFwd) < 0.35 && brakeInput > 0.2 && Math.abs(driveForce) < 100) {
      newVFwd = 0;
    }

    // Lateral Grip, Drifting, Drivetrain Behavior & Yaw
    const wheelbase = this.spec.dimensions.wheelbase;
    const corneringStiffness =
      totalGrip * (isArcade ? 11.5 : 8.8) * (input.handbrake ? 0.42 : 1.0);

    // Ackermann / bicycle steering yaw target
    const turnRadius =
      Math.abs(s.steeringAngle) > 0.005
        ? wheelbase / Math.tan(s.steeringAngle)
        : 1e6;
    const desiredYawRate =
      Math.abs(s.steeringAngle) > 0.005 ? newVFwd / turnRadius : 0;

    // Drivetrain oversteer / understeer bias
    let yawMultiplier = 1.0;
    if (this.spec.drivetrain === 'RWD' && throttle > 0.5 && Math.abs(s.steeringAngle) > 0.08) {
      yawMultiplier = isArcade ? 1.1 : 1.28; // Power oversteer
    } else if (this.spec.drivetrain === 'FWD' && throttle > 0.65 && speedMs > 12) {
      yawMultiplier = 0.86; // Understeer under heavy throttle
    }

    const yawResponse = isArcade ? 12.0 : 8.5;
    this.angularVelocityY +=
      (desiredYawRate * yawMultiplier - this.angularVelocityY) *
      Math.min(1, yawResponse * clampedDt);

    // Lateral velocity damping (tire lateral grip)
    const lateralDamping = Math.exp(-corneringStiffness * clampedDt);
    let newVLat = vLat * lateralDamping;

    // ESC (Electronic Stability Control)
    s.escActive = false;
    const slipAngleRatio = Math.abs(newVLat) / Math.max(3, Math.abs(newVFwd));
    if (useEsc && slipAngleRatio > 0.28 && speedMs > 8) {
      newVLat *= 0.86;
      this.angularVelocityY *= 0.9;
      s.escActive = true;
    }

    s.wheelSlip = Math.min(
      1,
      slipAngleRatio * 1.6 +
        (s.tcsActive ? 0.25 : 0) +
        (input.handbrake && speedMs > 4 ? 0.65 : 0)
    );

    // Update heading
    s.heading += this.angularVelocityY * clampedDt;

    // Reconstruct world velocity
    const newSinH = Math.sin(s.heading);
    const newCosH = Math.cos(s.heading);
    const nFwdX = -newSinH;
    const nFwdZ = -newCosH;
    const nRightX = newCosH;
    const nRightZ = -newSinH;

    s.velocity.x = nFwdX * newVFwd + nRightX * newVLat;
    s.velocity.z = nFwdZ * newVFwd + nRightZ * newVLat;

    // Integrate position
    const prevX = s.position.x;
    const prevZ = s.position.z;
    s.position.x += s.velocity.x * clampedDt;
    s.position.z += s.velocity.z * clampedDt;
    s.position.y = surfaceSample.groundHeight;

    // Distance traveled
    const distMeters = Math.hypot(s.position.x - prevX, s.position.z - prevZ);
    const distKm = distMeters / 1000;
    s.odometerKm += distKm;
    s.tripKm += distKm;

    // Weight transfer (Pitch & Roll)
    const targetPitch = Math.max(-0.07, Math.min(0.07, -accelFwd * 0.0045));
    const latAccel = this.angularVelocityY * newVFwd;
    const targetRoll = Math.max(-0.09, Math.min(0.09, latAccel * 0.0055));
    s.pitch += (targetPitch - s.pitch) * Math.min(1, 10 * clampedDt);
    s.roll += (targetRoll - s.roll) * Math.min(1, 10 * clampedDt);

    // Suspension compression (FL, FR, RL, RR)
    const baseComp = 0.35 + (this.customization.rideHeightOffset < 0 ? 0.08 : -0.05);
    const bump = surfaceSample.bump;
    s.suspensionCompression = [
      Math.max(0.05, Math.min(0.95, baseComp - s.pitch * 2.2 - s.roll * 2.4 + bump)),
      Math.max(0.05, Math.min(0.95, baseComp - s.pitch * 2.2 + s.roll * 2.4 + bump)),
      Math.max(0.05, Math.min(0.95, baseComp + s.pitch * 2.2 - s.roll * 2.4 - bump * 0.6)),
      Math.max(0.05, Math.min(0.95, baseComp + s.pitch * 2.2 + s.roll * 2.4 - bump * 0.6)),
    ];

    // Fuel / Battery consumption
    if (ownership.realisticFuelConsumption && s.engineRunning) {
      const ratePerKm =
        this.spec.fuelType === 'Electric'
          ? 0.28 + throttle * 0.35
          : 0.14 + (this.spec.horsepower / 400) * 0.18 + throttle * 0.22;
      const idleDrain = 0.0015 * clampedDt;
      s.fuelOrBatteryPct = Math.max(
        0,
        s.fuelOrBatteryPct - (distKm * ratePerKm + idleDrain)
      );
    }

    // Tire wear & dirt accumulation
    if (ownership.tireWearEnabled) {
      s.tireWearPct = Math.max(
        10,
        s.tireWearPct - (distKm * 0.08 + s.wheelSlip * 0.03 * clampedDt)
      );
    }
    if (
      effectiveSurface === 'Dirt' ||
      effectiveSurface === 'Mud' ||
      effectiveSurface === 'Sand' ||
      weather === 'Rain' ||
      weather === 'HeavyRain'
    ) {
      s.dirtPct = Math.min(100, s.dirtPct + distKm * 6.0);
    }

    // Engine temperature
    const targetTemp = s.engineRunning
      ? this.spec.fuelType === 'Electric'
        ? 45 + throttle * 20
        : 88 + throttle * 14 + (s.rpm / this.spec.maxRpm) * 10
      : 28;
    s.engineTempC += (targetTemp - s.engineTempC) * Math.min(1, 0.25 * clampedDt);

    // Indicator blink timer tracked externally or via state
    this.indicatorTimer += clampedDt;
  }

  public applyCollision(normalX: number, normalZ: number, impactSpeedMs: number, realisticDamage: boolean): void {
    const s = this.state;
    // Reflect & damp velocity
    const dot = s.velocity.x * normalX + s.velocity.z * normalZ;
    if (dot < 0) {
      const restitution = 0.32;
      s.velocity.x -= (1 + restitution) * dot * normalX;
      s.velocity.z -= (1 + restitution) * dot * normalZ;
      s.velocity.x *= 0.72;
      s.velocity.z *= 0.72;
      // Push out slightly
      s.position.x += normalX * 0.35;
      s.position.z += normalZ * 0.35;
    }

    if (realisticDamage && impactSpeedMs > 4) {
      const dmg = Math.min(35, (impactSpeedMs - 4) * 1.4);
      s.damagePct = Math.min(100, s.damagePct + dmg);
    }
  }

  public repair(): void {
    this.state.damagePct = 0;
    this.state.tireWearPct = 100;
  }

  public wash(): void {
    this.state.dirtPct = 0;
  }

  public refuelOrRecharge(amountPct = 100): void {
    this.state.fuelOrBatteryPct = Math.min(100, this.state.fuelOrBatteryPct + amountPct);
  }
}
