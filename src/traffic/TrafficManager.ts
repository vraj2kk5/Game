import * as THREE from 'three';
import { CHUNK_SIZE, TrafficSignalState, WorldManager } from '@/world/WorldManager';

export type TrafficVehicleType =
  | 'Car'
  | 'Truck'
  | 'Bus'
  | 'Motorcycle'
  | 'AutoRickshaw'
  | 'CommercialVan'
  | 'Emergency';

interface TrafficAgent {
  id: number;
  type: TrafficVehicleType;
  mesh: THREE.Group;
  x: number;
  z: number;
  axis: 'x' | 'z';
  dir: 1 | -1;
  speed: number;
  maxSpeed: number;
  length: number;
  width: number;
  emergencyLights?: THREE.Mesh[];
}

export class TrafficManager {
  private agents: TrafficAgent[] = [];
  private nextId = 1;
  private scene: THREE.Scene;

  constructor(scene: THREE.Scene) {
    this.scene = scene;
  }

  public update(
    dt: number,
    playerX: number,
    playerZ: number,
    playerSpeedMs: number,
    density: number,
    enabled: boolean,
    world: WorldManager,
    elapsedTime: number
  ): void {
    const targetCount = enabled ? Math.round(density * 22) : 0;

    // Despawn agents too far from player
    for (let i = this.agents.length - 1; i >= 0; i--) {
      const a = this.agents[i];
      const dist = Math.hypot(a.x - playerX, a.z - playerZ);
      if (!enabled || dist > 260) {
        this.scene.remove(a.mesh);
        this.disposeMesh(a.mesh);
        this.agents.splice(i, 1);
      }
    }

    // Spawn new agents off-screen (110m - 220m away)
    let spawnAttempts = 0;
    while (this.agents.length < targetCount && spawnAttempts < 4) {
      spawnAttempts++;
      this.trySpawnAgent(playerX, playerZ);
    }

    const signals = world.getActiveSignals();

    // Update each traffic agent
    for (const a of this.agents) {
      let desiredSpeed = a.maxSpeed;

      // 1. Check distance to player in front
      const dxP = playerX - a.x;
      const dzP = playerZ - a.z;
      const distP = Math.hypot(dxP, dzP);
      if (distP < 24) {
        const dotFwd =
          a.axis === 'z' ? dzP * a.dir : dxP * a.dir;
        const latDist = a.axis === 'z' ? Math.abs(dxP) : Math.abs(dzP);
        if (dotFwd > 0 && latDist < 3.2) {
          desiredSpeed = Math.min(desiredSpeed, Math.max(0, playerSpeedMs * 0.9));
          if (distP < 10) desiredSpeed = 0;
        }
      }

      // 2. Check distance to other traffic agents ahead in same lane
      for (const other of this.agents) {
        if (other.id === a.id || other.axis !== a.axis || other.dir !== a.dir) continue;
        const dFwd =
          a.axis === 'z' ? (other.z - a.z) * a.dir : (other.x - a.x) * a.dir;
        const dLat =
          a.axis === 'z' ? Math.abs(other.x - a.x) : Math.abs(other.z - a.z);
        if (dFwd > 0 && dFwd < 22 && dLat < 2.5) {
          desiredSpeed = Math.min(desiredSpeed, other.speed * 0.85);
          if (dFwd < (a.length + other.length) * 0.75 + 3) {
            desiredSpeed = 0;
          }
        }
      }

      // 3. Check traffic signals ahead
      for (const sig of signals) {
        const dFwd =
          a.axis === 'z' ? (sig.z - a.z) * a.dir : (sig.x - a.x) * a.dir;
        const dLat =
          a.axis === 'z' ? Math.abs(sig.x - a.x) : Math.abs(sig.z - a.z);
        if (dFwd > 3 && dFwd < 22 && dLat < 12) {
          const hasGreen = a.axis === 'z' ? sig.nsGreen : !sig.nsGreen && !sig.nsYellow;
          if (!hasGreen) {
            desiredSpeed = 0;
          }
        }
      }

      // Smooth acceleration / braking
      const accelRate = desiredSpeed > a.speed ? 4.5 : 9.0;
      a.speed += (desiredSpeed - a.speed) * Math.min(1, accelRate * dt);

      // Move along axis
      if (a.axis === 'z') {
        a.z += a.dir * a.speed * dt;
      } else {
        a.x += a.dir * a.speed * dt;
      }

      // Intersection turning chance
      const nearChunkX = Math.round(a.x / CHUNK_SIZE) * CHUNK_SIZE;
      const nearChunkZ = Math.round(a.z / CHUNK_SIZE) * CHUNK_SIZE;
      if (
        Math.abs(a.x - nearChunkX) < 4.5 &&
        Math.abs(a.z - nearChunkZ) < 4.5 &&
        Math.random() < 0.015
      ) {
        a.axis = a.axis === 'z' ? 'x' : 'z';
        a.dir = Math.random() > 0.5 ? 1 : -1;
        const laneOffset = 3.2;
        if (a.axis === 'z') {
          a.x = nearChunkX + (a.dir === 1 ? -laneOffset : laneOffset);
        } else {
          a.z = nearChunkZ + (a.dir === 1 ? laneOffset : -laneOffset);
        }
      }

      const surf = world.sampleSurface(a.x, a.z);
      a.mesh.position.set(a.x, surf.groundHeight, a.z);
      a.mesh.rotation.y =
        a.axis === 'z'
          ? a.dir === 1
            ? Math.PI
            : 0
          : a.dir === 1
            ? -Math.PI / 2
            : Math.PI / 2;

      // Emergency flashing lights
      if (a.emergencyLights && a.emergencyLights.length === 2) {
        const flash = Math.floor(elapsedTime * 8) % 2 === 0;
        (a.emergencyLights[0].material as THREE.MeshBasicMaterial).color.setHex(
          flash ? 0xff0000 : 0x220000
        );
        (a.emergencyLights[1].material as THREE.MeshBasicMaterial).color.setHex(
          !flash ? 0x0066ff : 0x000022
        );
      }
    }
  }

  public checkPlayerCollision(
    px: number,
    pz: number,
    pRadius: number
  ): { hit: boolean; nx: number; nz: number } {
    for (const a of this.agents) {
      const r = Math.max(a.width, a.length) * 0.45 + pRadius;
      const dx = px - a.x;
      const dz = pz - a.z;
      const distSq = dx * dx + dz * dz;
      if (distSq < r * r) {
        const dist = Math.sqrt(distSq) || 0.01;
        a.speed = 0; // Stop traffic vehicle on impact
        return { hit: true, nx: dx / dist, nz: dz / dist };
      }
    }
    return { hit: false, nx: 0, nz: 0 };
  }

  public getAgentPositions(): Array<{ x: number; z: number; type: TrafficVehicleType }> {
    return this.agents.map((a) => ({ x: a.x, z: a.z, type: a.type }));
  }

  private trySpawnAgent(playerX: number, playerZ: number): void {
    const axis: 'x' | 'z' = Math.random() > 0.5 ? 'z' : 'x';
    const dir: 1 | -1 = Math.random() > 0.5 ? 1 : -1;
    const laneOffset = 3.2;

    const baseCx = Math.round(playerX / CHUNK_SIZE);
    const baseCz = Math.round(playerZ / CHUNK_SIZE);
    const offsetRoad = Math.floor(Math.random() * 3) - 1;
    const distAlong = (110 + Math.random() * 100) * (Math.random() > 0.5 ? 1 : -1);

    let x = 0;
    let z = 0;
    if (axis === 'z') {
      x = (baseCx + offsetRoad) * CHUNK_SIZE + (dir === 1 ? -laneOffset : laneOffset);
      z = playerZ + distAlong;
    } else {
      z = (baseCz + offsetRoad) * CHUNK_SIZE + (dir === 1 ? laneOffset : -laneOffset);
      x = playerX + distAlong;
    }

    if (Math.hypot(x - playerX, z - playerZ) < 95) return;

    const types: TrafficVehicleType[] = [
      'Car',
      'Car',
      'Car',
      'AutoRickshaw',
      'Motorcycle',
      'Truck',
      'Bus',
      'CommercialVan',
      'Emergency',
    ];
    const type = types[Math.floor(Math.random() * types.length)];
    const { mesh, length, width, maxSpeed, emergencyLights } = this.buildTrafficMesh(type);
    mesh.position.set(x, 0, z);
    this.scene.add(mesh);

    this.agents.push({
      id: this.nextId++,
      type,
      mesh,
      x,
      z,
      axis,
      dir,
      speed: maxSpeed * 0.6,
      maxSpeed,
      length,
      width,
      emergencyLights,
    });
  }

  private buildTrafficMesh(type: TrafficVehicleType): {
    mesh: THREE.Group;
    length: number;
    width: number;
    maxSpeed: number;
    emergencyLights?: THREE.Mesh[];
  } {
    const g = new THREE.Group();
    const carColors = [0xef4444, 0x3b82f6, 0x10b981, 0xf59e0b, 0xe2e8f0, 0x475569, 0x8b5cf6];
    const randColor = carColors[Math.floor(Math.random() * carColors.length)];

    let length = 4.3;
    let width = 1.8;
    let height = 1.45;
    let maxSpeed = 14 + Math.random() * 5; // m/s (~50-70 km/h)
    let emergencyLights: THREE.Mesh[] | undefined;

    if (type === 'AutoRickshaw') {
      length = 2.6;
      width = 1.3;
      height = 1.65;
      maxSpeed = 10;
      const base = new THREE.Mesh(
        new THREE.BoxGeometry(width, 0.7, length),
        new THREE.MeshStandardMaterial({ color: 0x15803d })
      );
      base.position.y = 0.55;
      g.add(base);
      const canopy = new THREE.Mesh(
        new THREE.BoxGeometry(width * 0.94, 0.75, length * 0.85),
        new THREE.MeshStandardMaterial({ color: 0xfacc15 })
      );
      canopy.position.y = 1.25;
      g.add(canopy);
    } else if (type === 'Motorcycle') {
      length = 2.0;
      width = 0.7;
      height = 1.1;
      maxSpeed = 16;
      const bike = new THREE.Mesh(
        new THREE.BoxGeometry(0.45, 0.75, 1.8),
        new THREE.MeshStandardMaterial({ color: 0x111827 })
      );
      bike.position.y = 0.6;
      g.add(bike);
    } else if (type === 'Truck') {
      length = 7.4;
      width = 2.3;
      height = 3.1;
      maxSpeed = 11.5;
      const cab = new THREE.Mesh(
        new THREE.BoxGeometry(width, 2.2, 2.2),
        new THREE.MeshStandardMaterial({ color: 0xd97706 })
      );
      cab.position.set(0, 1.4, -2.4);
      g.add(cab);
      const cargo = new THREE.Mesh(
        new THREE.BoxGeometry(width, 2.6, 4.8),
        new THREE.MeshStandardMaterial({ color: 0x94a3b8 })
      );
      cargo.position.set(0, 1.65, 1.2);
      g.add(cargo);
    } else if (type === 'Bus') {
      length = 9.2;
      width = 2.4;
      height = 3.0;
      maxSpeed = 11;
      const bus = new THREE.Mesh(
        new THREE.BoxGeometry(width, 2.5, length),
        new THREE.MeshStandardMaterial({ color: 0xdc2626 })
      );
      bus.position.y = 1.55;
      g.add(bus);
    } else if (type === 'CommercialVan') {
      length = 4.9;
      width = 1.95;
      height = 2.1;
      maxSpeed = 13.5;
      const van = new THREE.Mesh(
        new THREE.BoxGeometry(width, 1.7, length),
        new THREE.MeshStandardMaterial({ color: 0xf8fafc })
      );
      van.position.y = 1.1;
      g.add(van);
    } else if (type === 'Emergency') {
      length = 4.8;
      width = 1.9;
      height = 1.7;
      maxSpeed = 19;
      const body = new THREE.Mesh(
        new THREE.BoxGeometry(width, 0.9, length),
        new THREE.MeshStandardMaterial({ color: 0xf8fafc })
      );
      body.position.y = 0.7;
      g.add(body);
      const cabin = new THREE.Mesh(
        new THREE.BoxGeometry(width * 0.85, 0.6, length * 0.5),
        new THREE.MeshStandardMaterial({ color: 0x1e293b })
      );
      cabin.position.y = 1.4;
      g.add(cabin);
      const rLight = new THREE.Mesh(
        new THREE.BoxGeometry(0.4, 0.16, 0.2),
        new THREE.MeshBasicMaterial({ color: 0xff0000 })
      );
      rLight.position.set(-0.3, 1.78, 0);
      const bLight = new THREE.Mesh(
        new THREE.BoxGeometry(0.4, 0.16, 0.2),
        new THREE.MeshBasicMaterial({ color: 0x0066ff })
      );
      bLight.position.set(0.3, 1.78, 0);
      g.add(rLight, bLight);
      emergencyLights = [rLight, bLight];
    } else {
      // Standard Car
      const body = new THREE.Mesh(
        new THREE.BoxGeometry(width, 0.75, length),
        new THREE.MeshStandardMaterial({ color: randColor, roughness: 0.35 })
      );
      body.position.y = 0.62;
      body.castShadow = true;
      g.add(body);
      const cabin = new THREE.Mesh(
        new THREE.BoxGeometry(width * 0.84, 0.55, length * 0.5),
        new THREE.MeshStandardMaterial({ color: 0x1e293b })
      );
      cabin.position.y = 1.25;
      g.add(cabin);
    }

    return { mesh: g, length, width, maxSpeed, emergencyLights };
  }

  private disposeMesh(g: THREE.Group): void {
    g.traverse((o) => {
      if (o instanceof THREE.Mesh) {
        o.geometry.dispose();
        if (Array.isArray(o.material)) o.material.forEach((m) => m.dispose());
        else o.material.dispose();
      }
    });
  }
}
