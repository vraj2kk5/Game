import {
  AudioSettings,
  EngineSoundProfile,
  VehiclePhysicsState,
  WeatherType,
} from '@/types/game';
import { EffectiveVehicleSpec } from '@/vehicles/VehicleCatalog';

export class AudioEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private engineGain: GainNode | null = null;
  private cabinFilter: BiquadFilterNode | null = null;
  private envGain: GainNode | null = null;
  private fxGain: GainNode | null = null;

  // Engine oscillators
  private oscPrimary: OscillatorNode | null = null;
  private oscHarmonic: OscillatorNode | null = null;
  private oscSub: OscillatorNode | null = null;
  private turboOsc: OscillatorNode | null = null;
  private turboGain: GainNode | null = null;

  // Noise sources (tire squeal, wind/road, rain)
  private noiseBuffer: AudioBuffer | null = null;
  private tireGain: GainNode | null = null;
  private tireFilter: BiquadFilterNode | null = null;
  private windGain: GainNode | null = null;
  private roadGain: GainNode | null = null;
  private rainGain: GainNode | null = null;

  // Horn
  private hornOsc1: OscillatorNode | null = null;
  private hornOsc2: OscillatorNode | null = null;
  private hornGain: GainNode | null = null;

  private initialized = false;
  private prevEngineRunning = true;
  private prevGear = 1;
  private prevThrottle = 0;
  private prevBlinkState = false;

  public init(): void {
    if (this.initialized) {
      if (this.ctx && this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
      return;
    }

    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return;

    this.ctx = new AudioCtx();
    this.masterGain = this.ctx.createGain();
    this.masterGain.gain.value = 0.7;
    this.masterGain.connect(this.ctx.destination);

    // Cabin acoustic low-pass filter (interior vs exterior)
    this.cabinFilter = this.ctx.createBiquadFilter();
    this.cabinFilter.type = 'lowpass';
    this.cabinFilter.frequency.value = 5000;
    this.cabinFilter.connect(this.masterGain);

    this.engineGain = this.ctx.createGain();
    this.engineGain.gain.value = 0.0;
    this.engineGain.connect(this.cabinFilter);

    this.envGain = this.ctx.createGain();
    this.envGain.gain.value = 0.6;
    this.envGain.connect(this.cabinFilter);

    this.fxGain = this.ctx.createGain();
    this.fxGain.gain.value = 0.7;
    this.fxGain.connect(this.masterGain);

    // Create shared white noise buffer
    const bufSize = this.ctx.sampleRate * 2;
    this.noiseBuffer = this.ctx.createBuffer(1, bufSize, this.ctx.sampleRate);
    const data = this.noiseBuffer.getChannelData(0);
    for (let i = 0; i < bufSize; i++) {
      data[i] = Math.random() * 2 - 1;
    }

    // Engine Oscillators
    this.oscPrimary = this.ctx.createOscillator();
    this.oscPrimary.type = 'sawtooth';
    this.oscHarmonic = this.ctx.createOscillator();
    this.oscHarmonic.type = 'triangle';
    this.oscSub = this.ctx.createOscillator();
    this.oscSub.type = 'sine';

    const oscHarmGain = this.ctx.createGain();
    oscHarmGain.gain.value = 0.45;
    const oscSubGain = this.ctx.createGain();
    oscSubGain.gain.value = 0.55;

    this.oscPrimary.connect(this.engineGain);
    this.oscHarmonic.connect(oscHarmGain);
    oscHarmGain.connect(this.engineGain);
    this.oscSub.connect(oscSubGain);
    oscSubGain.connect(this.engineGain);

    this.oscPrimary.start();
    this.oscHarmonic.start();
    this.oscSub.start();

    // Turbo spool oscillator
    this.turboOsc = this.ctx.createOscillator();
    this.turboOsc.type = 'sine';
    this.turboGain = this.ctx.createGain();
    this.turboGain.gain.value = 0;
    this.turboOsc.connect(this.turboGain);
    this.turboGain.connect(this.cabinFilter);
    this.turboOsc.start();

    // Tire Squeal Loop
    const tireSrc = this.ctx.createBufferSource();
    tireSrc.buffer = this.noiseBuffer;
    tireSrc.loop = true;
    this.tireFilter = this.ctx.createBiquadFilter();
    this.tireFilter.type = 'bandpass';
    this.tireFilter.frequency.value = 1350;
    this.tireFilter.Q.value = 6.5;
    this.tireGain = this.ctx.createGain();
    this.tireGain.gain.value = 0;
    tireSrc.connect(this.tireFilter);
    this.tireFilter.connect(this.tireGain);
    this.tireGain.connect(this.envGain);
    tireSrc.start();

    // Wind Loop
    const windSrc = this.ctx.createBufferSource();
    windSrc.buffer = this.noiseBuffer;
    windSrc.loop = true;
    const windFilter = this.ctx.createBiquadFilter();
    windFilter.type = 'lowpass';
    windFilter.frequency.value = 650;
    this.windGain = this.ctx.createGain();
    this.windGain.gain.value = 0;
    windSrc.connect(windFilter);
    windFilter.connect(this.windGain);
    this.windGain.connect(this.envGain);
    windSrc.start();

    // Road Noise Loop
    const roadSrc = this.ctx.createBufferSource();
    roadSrc.buffer = this.noiseBuffer;
    roadSrc.loop = true;
    const roadFilter = this.ctx.createBiquadFilter();
    roadFilter.type = 'lowpass';
    roadFilter.frequency.value = 280;
    this.roadGain = this.ctx.createGain();
    this.roadGain.gain.value = 0;
    roadSrc.connect(roadFilter);
    roadFilter.connect(this.roadGain);
    this.roadGain.connect(this.envGain);
    roadSrc.start();

    // Rain Loop
    const rainSrc = this.ctx.createBufferSource();
    rainSrc.buffer = this.noiseBuffer;
    rainSrc.loop = true;
    const rainFilter = this.ctx.createBiquadFilter();
    rainFilter.type = 'bandpass';
    rainFilter.frequency.value = 1800;
    rainFilter.Q.value = 0.7;
    this.rainGain = this.ctx.createGain();
    this.rainGain.gain.value = 0;
    rainSrc.connect(rainFilter);
    rainFilter.connect(this.rainGain);
    this.rainGain.connect(this.envGain);
    rainSrc.start();

    // Dual-tone Horn
    this.hornOsc1 = this.ctx.createOscillator();
    this.hornOsc1.type = 'sawtooth';
    this.hornOsc1.frequency.value = 410;
    this.hornOsc2 = this.ctx.createOscillator();
    this.hornOsc2.type = 'sawtooth';
    this.hornOsc2.frequency.value = 515;
    const hornFilter = this.ctx.createBiquadFilter();
    hornFilter.type = 'lowpass';
    hornFilter.frequency.value = 1600;
    this.hornGain = this.ctx.createGain();
    this.hornGain.gain.value = 0;
    this.hornOsc1.connect(hornFilter);
    this.hornOsc2.connect(hornFilter);
    hornFilter.connect(this.hornGain);
    this.hornGain.connect(this.fxGain);
    this.hornOsc1.start();
    this.hornOsc2.start();

    this.initialized = true;
  }

  private getProfileConfig(profile: EngineSoundProfile): {
    baseFreq: number;
    harmRatio: number;
    wave: OscillatorType;
  } {
    switch (profile) {
      case 'Inline3_Economy':
        return { baseFreq: 26, harmRatio: 1.5, wave: 'sawtooth' };
      case 'Inline4_Turbo':
        return { baseFreq: 30, harmRatio: 2.0, wave: 'sawtooth' };
      case 'Inline4_Diesel':
        return { baseFreq: 22, harmRatio: 1.33, wave: 'square' };
      case 'V6_Luxury':
        return { baseFreq: 34, harmRatio: 1.5, wave: 'sawtooth' };
      case 'V8_Muscle':
        return { baseFreq: 25, harmRatio: 2.0, wave: 'sawtooth' };
      case 'Flat6_Sports':
        return { baseFreq: 36, harmRatio: 1.5, wave: 'sawtooth' };
      case 'V10_Supercar':
        return { baseFreq: 42, harmRatio: 2.5, wave: 'sawtooth' };
      case 'V12_Hypercar':
        return { baseFreq: 48, harmRatio: 2.0, wave: 'sawtooth' };
      case 'Electric_Whine':
        return { baseFreq: 110, harmRatio: 2.0, wave: 'sine' };
    }
  }

  public update(
    state: VehiclePhysicsState,
    spec: EffectiveVehicleSpec,
    settings: AudioSettings,
    weather: WeatherType,
    isInterior: boolean,
    elapsedTime: number
  ): void {
    if (!this.initialized || !this.ctx || !this.masterGain) return;

    const now = this.ctx.currentTime;
    const master = settings.muted ? 0 : settings.masterVolume;
    this.masterGain.gain.setTargetAtTime(master, now, 0.04);

    // Interior vs Exterior cabin muffling
    const cutoff = isInterior ? 1050 : 6500;
    this.cabinFilter!.frequency.setTargetAtTime(cutoff, now, 0.08);

    // Startup / Shutdown detection
    if (state.engineRunning !== this.prevEngineRunning) {
      if (state.engineRunning) {
        this.playStartupSound(spec.fuelType === 'Electric');
      } else {
        this.playShutdownSound();
      }
      this.prevEngineRunning = state.engineRunning;
    }

    // Gear shift clunk
    if (state.gear !== this.prevGear && spec.fuelType !== 'Electric') {
      this.playShiftSound();
      this.prevGear = state.gear;
    }

    // Turbo blow-off valve on throttle lift
    if (
      spec.hasBlowoffValve &&
      this.prevThrottle > 0.6 &&
      state.throttle < 0.2 &&
      state.rpm > spec.redlineRpm * 0.48
    ) {
      this.playBlowoffSound();
    }
    this.prevThrottle = state.throttle;

    // Indicator click
    const blinkOn = Math.floor(elapsedTime * 2.4) % 2 === 0;
    if ((state.leftIndicator || state.rightIndicator || state.hazardLights) && blinkOn !== this.prevBlinkState) {
      this.playIndicatorTick(blinkOn);
    }
    this.prevBlinkState = blinkOn;

    // Engine Audio
    const cfg = this.getProfileConfig(spec.soundProfile);
    if (this.oscPrimary!.type !== cfg.wave) {
      this.oscPrimary!.type = cfg.wave;
    }

    if (!state.engineRunning) {
      this.engineGain!.gain.setTargetAtTime(0, now, 0.08);
      this.turboGain!.gain.setTargetAtTime(0, now, 0.08);
    } else if (spec.fuelType === 'Electric') {
      const speedNorm = Math.min(1, state.speedKmh / 240);
      const freq = 110 + speedNorm * 680 + state.throttle * 60;
      this.oscPrimary!.frequency.setTargetAtTime(freq, now, 0.03);
      this.oscHarmonic!.frequency.setTargetAtTime(freq * 2.02, now, 0.03);
      this.oscSub!.frequency.setTargetAtTime(freq * 0.5, now, 0.03);
      const vol = (0.04 + speedNorm * 0.14 + state.throttle * 0.08) * settings.engineVolume;
      this.engineGain!.gain.setTargetAtTime(vol, now, 0.05);
      this.turboGain!.gain.setTargetAtTime(0, now, 0.05);
    } else {
      const rpmRatio = Math.max(0.08, state.rpm / spec.maxRpm);
      const freq = cfg.baseFreq + rpmRatio * cfg.baseFreq * 4.4;
      this.oscPrimary!.frequency.setTargetAtTime(freq, now, 0.025);
      this.oscHarmonic!.frequency.setTargetAtTime(freq * cfg.harmRatio, now, 0.025);
      this.oscSub!.frequency.setTargetAtTime(freq * 0.5, now, 0.025);

      const exhaustFactor = 1 + spec.exhaustBoost * 0.22;
      const loadVol = 0.12 + state.throttle * 0.14 + rpmRatio * 0.12;
      this.engineGain!.gain.setTargetAtTime(
        loadVol * exhaustFactor * settings.engineVolume * (isInterior ? 0.72 : 1.0),
        now,
        0.04
      );

      // Turbo whistle
      if (spec.hasTurbo && state.rpm > spec.idleRpm + 1000) {
        const spool = Math.max(0, (rpmRatio - 0.28) * state.throttle);
        this.turboOsc!.frequency.setTargetAtTime(1400 + spool * 2600, now, 0.06);
        this.turboGain!.gain.setTargetAtTime(
          spool * 0.055 * settings.engineVolume,
          now,
          0.06
        );
      } else {
        this.turboGain!.gain.setTargetAtTime(0, now, 0.08);
      }
    }

    // Tire Squeal
    const squeal =
      state.grounded && state.speedKmh > 12
        ? Math.min(0.28, Math.max(0, (state.wheelSlip - 0.18) * 0.4))
        : 0;
    this.tireGain!.gain.setTargetAtTime(
      squeal * settings.effectsVolume,
      now,
      0.04
    );

    // Wind & Road Noise
    const speedFactor = Math.min(1, state.speedKmh / 220);
    this.windGain!.gain.setTargetAtTime(
      speedFactor * speedFactor * 0.22 * settings.environmentVolume * (isInterior ? 0.55 : 1.0),
      now,
      0.08
    );
    const roughMult =
      state.surface === 'Gravel' || state.surface === 'Dirt' ? 2.1 : 1.0;
    this.roadGain!.gain.setTargetAtTime(
      speedFactor * 0.15 * roughMult * settings.environmentVolume,
      now,
      0.08
    );

    // Rain Noise
    const rainVol =
      weather === 'HeavyRain' || weather === 'Thunderstorm'
        ? 0.26
        : weather === 'Rain'
          ? 0.14
          : 0;
    this.rainGain!.gain.setTargetAtTime(
      rainVol * settings.environmentVolume * (isInterior ? 0.65 : 1.0),
      now,
      0.2
    );

    // Horn
    this.hornGain!.gain.setTargetAtTime(
      state.hornActive ? 0.18 * settings.effectsVolume : 0,
      now,
      0.015
    );
  }

  private playStartupSound(isEv: boolean): void {
    if (!this.ctx || !this.fxGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    if (isEv) {
      osc.type = 'sine';
      osc.frequency.setValueAtTime(320, now);
      osc.frequency.exponentialRampToValueAtTime(640, now + 0.35);
      g.gain.setValueAtTime(0.12, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.4);
    } else {
      osc.type = 'sawtooth';
      osc.frequency.setValueAtTime(42, now);
      osc.frequency.linearRampToValueAtTime(115, now + 0.28);
      osc.frequency.exponentialRampToValueAtTime(55, now + 0.65);
      g.gain.setValueAtTime(0.18, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.7);
    }
    osc.connect(g);
    g.connect(this.fxGain);
    osc.start(now);
    osc.stop(now + 0.72);
  }

  private playShutdownSound(): void {
    if (!this.ctx || !this.fxGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(90, now);
    osc.frequency.exponentialRampToValueAtTime(28, now + 0.35);
    g.gain.setValueAtTime(0.15, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.38);
    osc.connect(g);
    g.connect(this.fxGain);
    osc.start(now);
    osc.stop(now + 0.4);
  }

  private playShiftSound(): void {
    if (!this.ctx || !this.fxGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(140, now);
    osc.frequency.exponentialRampToValueAtTime(55, now + 0.08);
    g.gain.setValueAtTime(0.12, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.09);
    osc.connect(g);
    g.connect(this.fxGain);
    osc.start(now);
    osc.stop(now + 0.1);
  }

  private playBlowoffSound(): void {
    if (!this.ctx || !this.fxGain || !this.noiseBuffer) return;
    const now = this.ctx.currentTime;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(3200, now);
    filter.frequency.exponentialRampToValueAtTime(1200, now + 0.22);
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.12, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.24);
    src.connect(filter);
    filter.connect(g);
    g.connect(this.fxGain);
    src.start(now);
    src.stop(now + 0.25);
  }

  private playIndicatorTick(high: boolean): void {
    if (!this.ctx || !this.fxGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'sine';
    osc.frequency.value = high ? 920 : 680;
    g.gain.setValueAtTime(0.05, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.03);
    osc.connect(g);
    g.connect(this.fxGain);
    osc.start(now);
    osc.stop(now + 0.035);
  }

  public playCollisionSound(impactSpeedMs: number): void {
    if (!this.ctx || !this.fxGain || !this.noiseBuffer) return;
    const now = this.ctx.currentTime;
    const intensity = Math.min(1, impactSpeedMs / 25);
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 360;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.35 * intensity, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.35);
    src.connect(filter);
    filter.connect(g);
    g.connect(this.fxGain);
    src.start(now);
    src.stop(now + 0.38);
  }

  public dispose(): void {
    if (this.ctx) {
      this.ctx.close().catch(() => {});
    }
  }
}
