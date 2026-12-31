import * as THREE from 'three';
import { TimePreset, WeatherType } from '@/types/game';

export class WeatherSystem {
  public weather: WeatherType = 'Clear';
  public timeOfDay = 13.0; // 0..24
  public autoTimeCycle = false;

  private sunLight: THREE.DirectionalLight;
  private hemiLight: THREE.HemisphereLight;
  private rainPoints: THREE.Points;
  private rainPositions: Float32Array;
  private lightningTimer = 0;
  private lightningFlash = 0;
  private scene: THREE.Scene;

  constructor(scene: THREE.Scene) {
    this.scene = scene;

    this.hemiLight = new THREE.HemisphereLight(0xdbeafe, 0x334155, 0.75);
    this.scene.add(this.hemiLight);

    this.sunLight = new THREE.DirectionalLight(0xfffbeb, 1.6);
    this.sunLight.position.set(60, 90, 40);
    this.sunLight.castShadow = true;
    this.sunLight.shadow.mapSize.set(1024, 1024);
    this.sunLight.shadow.camera.near = 10;
    this.sunLight.shadow.camera.far = 220;
    const d = 65;
    this.sunLight.shadow.camera.left = -d;
    this.sunLight.shadow.camera.right = d;
    this.sunLight.shadow.camera.top = d;
    this.sunLight.shadow.camera.bottom = -d;
    this.sunLight.shadow.bias = -0.0005;
    this.scene.add(this.sunLight);
    this.scene.add(this.sunLight.target);

    // Rain particle system (1200 particles — lightweight for GTX 1650)
    const count = 1200;
    this.rainPositions = new Float32Array(count * 3);
    for (let i = 0; i < count; i++) {
      this.rainPositions[i * 3] = (Math.random() - 0.5) * 60;
      this.rainPositions[i * 3 + 1] = Math.random() * 25;
      this.rainPositions[i * 3 + 2] = (Math.random() - 0.5) * 60;
    }
    const rainGeo = new THREE.BufferGeometry();
    rainGeo.setAttribute('position', new THREE.BufferAttribute(this.rainPositions, 3));
    const rainMat = new THREE.PointsMaterial({
      color: 0xa5f3fc,
      size: 0.16,
      transparent: true,
      opacity: 0.65,
    });
    this.rainPoints = new THREE.Points(rainGeo, rainMat);
    this.rainPoints.visible = false;
    this.scene.add(this.rainPoints);

    this.scene.fog = new THREE.FogExp2(0x93c5fd, 0.0022);
  }

  public setTimePreset(preset: TimePreset): void {
    switch (preset) {
      case 'Sunrise':
        this.timeOfDay = 6.25;
        break;
      case 'Day':
        this.timeOfDay = 13.0;
        break;
      case 'Sunset':
        this.timeOfDay = 18.25;
        break;
      case 'Night':
        this.timeOfDay = 22.5;
        break;
    }
  }

  public configureShadows(enabled: boolean, mapSize: 512 | 1024 | 2048): void {
    this.sunLight.castShadow = enabled;
    if (this.sunLight.shadow.mapSize.width !== mapSize) {
      this.sunLight.shadow.mapSize.set(mapSize, mapSize);
      this.sunLight.shadow.map?.dispose();
      this.sunLight.shadow.map = null;
    }
  }

  public update(
    dt: number,
    playerX: number,
    playerZ: number,
    particlesEnabled: boolean,
    drawDistance: number
  ): void {
    if (this.autoTimeCycle) {
      this.timeOfDay = (this.timeOfDay + dt * 0.05) % 24;
    }

    // Sun angle
    const sunAngle = ((this.timeOfDay - 6) / 24) * Math.PI * 2;
    const sunY = Math.sin(sunAngle) * 100;
    const sunX = Math.cos(sunAngle) * 90;

    this.sunLight.position.set(playerX + sunX, Math.max(12, sunY), playerZ + 45);
    this.sunLight.target.position.set(playerX, 0, playerZ);
    this.sunLight.target.updateMatrixWorld();

    // Sky & Light colors based on time & weather
    const isNight = this.timeOfDay < 5.5 || this.timeOfDay > 19.2;
    const isTwilight =
      (this.timeOfDay >= 5.5 && this.timeOfDay <= 7.2) ||
      (this.timeOfDay >= 17.5 && this.timeOfDay <= 19.2);

    let skyColor = new THREE.Color(0x7dd3fc);
    let sunIntensity = 1.65;
    let hemiIntensity = 0.75;

    if (isNight) {
      skyColor = new THREE.Color(0x090d1a);
      sunIntensity = 0.22;
      hemiIntensity = 0.25;
      this.sunLight.color.setHex(0x64748b);
    } else if (isTwilight) {
      skyColor = new THREE.Color(0xf97316).lerp(new THREE.Color(0x1e293b), 0.45);
      sunIntensity = 0.95;
      hemiIntensity = 0.48;
      this.sunLight.color.setHex(0xfdba74);
    } else {
      this.sunLight.color.setHex(0xfffbeb);
    }

    if (this.weather === 'Cloudy' || this.weather === 'Rain') {
      skyColor.lerp(new THREE.Color(0x475569), 0.55);
      sunIntensity *= 0.55;
    } else if (this.weather === 'HeavyRain' || this.weather === 'Thunderstorm') {
      skyColor.lerp(new THREE.Color(0x1e293b), 0.75);
      sunIntensity *= 0.35;
    } else if (this.weather === 'Fog') {
      skyColor.lerp(new THREE.Color(0x94a3b8), 0.7);
      sunIntensity *= 0.45;
    }

    // Thunderstorm lightning
    if (this.weather === 'Thunderstorm') {
      this.lightningTimer -= dt;
      if (this.lightningTimer <= 0) {
        this.lightningFlash = 1.0;
        this.lightningTimer = 4 + Math.random() * 8;
      }
      if (this.lightningFlash > 0) {
        sunIntensity += this.lightningFlash * 3.5;
        skyColor.lerp(new THREE.Color(0xe0f2fe), this.lightningFlash * 0.6);
        this.lightningFlash = Math.max(0, this.lightningFlash - dt * 5);
      }
    }

    this.scene.background = skyColor;
    const baseFog =
      this.weather === 'Fog'
        ? 0.016
        : this.weather === 'HeavyRain' || this.weather === 'Thunderstorm'
          ? 0.0085
          : this.weather === 'Rain'
            ? 0.0055
            : Math.max(0.0018, 0.7 / drawDistance);

    if (this.scene.fog instanceof THREE.FogExp2) {
      this.scene.fog.color.copy(skyColor);
      this.scene.fog.density = baseFog;
    }

    this.sunLight.intensity = sunIntensity;
    this.hemiLight.intensity = hemiIntensity;

    // Rain particles
    const isRaining =
      particlesEnabled &&
      (this.weather === 'Rain' ||
        this.weather === 'HeavyRain' ||
        this.weather === 'Thunderstorm');
    this.rainPoints.visible = isRaining;
    if (isRaining) {
      this.rainPoints.position.set(playerX, 0, playerZ);
      const speed = this.weather === 'Rain' ? 22 : 34;
      for (let i = 0; i < this.rainPositions.length; i += 3) {
        this.rainPositions[i + 1] -= speed * dt;
        if (this.rainPositions[i + 1] < 0) {
          this.rainPositions[i + 1] = 24;
        }
      }
      this.rainPoints.geometry.attributes.position.needsUpdate = true;
    }
  }
}
