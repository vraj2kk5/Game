import * as THREE from 'three';
import { BiomeType, Landmark, SurfaceType } from '@/types/game';
import { WorldSurfaceSample } from '@/physics/VehiclePhysics';
import { ProceduralTextures } from '@/utils/ProceduralTextures';

export const CHUNK_SIZE = 160;
export const ROAD_WIDTH = 14;
export const HIGHWAY_WIDTH = 20;

export interface ColliderBox {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

export interface TrafficSignalState {
  x: number;
  z: number;
  nsGreen: boolean; // true = North-South green, false = East-West green
  nsYellow: boolean;
  ewYellow: boolean;
  lightNS: THREE.MeshBasicMaterial[];
  lightEW: THREE.MeshBasicMaterial[];
}

interface WorldChunk {
  key: string;
  cx: number;
  cz: number;
  group: THREE.Group;
  colliders: ColliderBox[];
  signals: TrafficSignalState[];
}

export const LANDMARKS: Landmark[] = [
  {
    id: 'city-center',
    name: 'Metro City Plaza',
    type: 'CityCenter',
    x: 0,
    z: 0,
    biome: 'City',
    description: 'Central business district with traffic signals and roundabouts.',
  },
  {
    id: 'garage-main',
    name: 'Apex Customs Garage',
    type: 'Garage',
    x: 38,
    z: 36,
    biome: 'City',
    description: 'Full vehicle customization, performance tuning, repair & wash.',
  },
  {
    id: 'dealership-main',
    name: 'Horizon Motors Dealership',
    type: 'Dealership',
    x: -40,
    z: 36,
    biome: 'City',
    description: 'Browse and test-drive all 17 vehicles.',
  },
  {
    id: 'petrol-city',
    name: 'Bharat Fuel Station',
    type: 'PetrolPump',
    x: 24,
    z: -48,
    biome: 'City',
    description: 'Refuel Petrol, Diesel, and CNG vehicles.',
  },
  {
    id: 'ev-city',
    name: 'Volta Supercharger Hub',
    type: 'EVCharger',
    x: -24,
    z: -48,
    biome: 'City',
    description: 'High-speed DC fast charging for Electric Vehicles.',
  },
  {
    id: 'toll-plaza',
    name: 'Expressway Toll Plaza',
    type: 'TollPlaza',
    x: 0,
    z: -320,
    biome: 'Highway',
    description: 'Multi-lane expressway toll gates.',
  },
  {
    id: 'indian-bazaar',
    name: 'Chandni Market Road',
    type: 'CityCenter',
    x: -160,
    z: 320,
    biome: 'IndianRoad',
    description: 'Bustling Indian-style street with speed breakers & roadside stalls.',
  },
  {
    id: 'coastal-bridge',
    name: 'Marina Coastal Bridge',
    type: 'CoastalView',
    x: 320,
    z: 0,
    biome: 'Coastal',
    description: 'Scenic oceanfront highway and coastal bridge.',
  },
  {
    id: 'mountain-tunnel',
    name: 'Sahyadri Mountain Tunnel',
    type: 'MountainPeak',
    x: -320,
    z: -160,
    biome: 'Mountain',
    description: 'Winding mountain roads, forest trails, and rock tunnel.',
  },
  {
    id: 'village-square',
    name: 'Sundarpur Village',
    type: 'Village',
    x: -320,
    z: 320,
    biome: 'Village',
    description: 'Peaceful countryside village with unpaved roads.',
  },
  {
    id: 'industrial-port',
    name: 'Navasheva Industrial Zone',
    type: 'Industrial',
    x: 320,
    z: -320,
    biome: 'Industrial',
    description: 'Warehouses, container yards, and heavy truck traffic.',
  },
  {
    id: 'parking-zone',
    name: 'Metro Parking Arena',
    type: 'ParkingZone',
    x: 160,
    z: 160,
    biome: 'Residential',
    description: 'Precision parking challenge bays.',
  },
];

export class WorldManager {
  private scene: THREE.Scene;
  private chunks = new Map<string, WorldChunk>();
  private oceanMesh: THREE.Mesh;
  private signalTimer = 0;

  // Shared Geometries & Materials to minimize draw calls / memory
  private asphaltMat: THREE.MeshStandardMaterial;
  private roadLineMat: THREE.MeshBasicMaterial;
  private yellowLineMat: THREE.MeshBasicMaterial;
  private buildingMats: THREE.MeshStandardMaterial[];

  constructor(scene: THREE.Scene) {
    this.scene = scene;

    this.asphaltMat = new THREE.MeshStandardMaterial({
      map: ProceduralTextures.getAsphaltTexture(),
      roughness: 0.85,
      metalness: 0.05,
    });
    this.roadLineMat = new THREE.MeshBasicMaterial({ color: 0xf1f5f9 });
    this.yellowLineMat = new THREE.MeshBasicMaterial({ color: 0xfacc15 });

    this.buildingMats = [
      new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.6, metalness: 0.2 }),
      new THREE.MeshStandardMaterial({ color: 0x475569, roughness: 0.5, metalness: 0.3 }),
      new THREE.MeshStandardMaterial({ color: 0x64748b, roughness: 0.7 }),
      new THREE.MeshStandardMaterial({ color: 0x1e293b, roughness: 0.4, metalness: 0.5 }),
    ];

    // Coastal Ocean Plane
    const oceanGeo = new THREE.PlaneGeometry(2400, 2400);
    const oceanMat = new THREE.MeshStandardMaterial({
      color: 0x0284c7,
      roughness: 0.15,
      metalness: 0.4,
    });
    this.oceanMesh = new THREE.Mesh(oceanGeo, oceanMat);
    this.oceanMesh.rotation.x = -Math.PI / 2;
    this.oceanMesh.position.set(600, -1.2, 0);
    this.oceanMesh.receiveShadow = true;
    this.scene.add(this.oceanMesh);
  }

  public getBiomeAt(x: number, z: number): BiomeType {
    const cx = Math.round(x / CHUNK_SIZE);
    const cz = Math.round(z / CHUNK_SIZE);

    if (Math.abs(cx) <= 1 && Math.abs(cz) <= 1) {
      return cx === -1 && cz === 1 ? 'IndianRoad' : 'City';
    }
    if (cx === 0 || cz === 0) {
      if (cx >= 2) return 'Coastal';
      if (cx <= -2) return 'Mountain';
      return 'Highway';
    }
    if (cx >= 2 && cz <= -2) return 'Industrial';
    if (cx >= 2) return 'Coastal';
    if (cx <= -2 && cz >= 2) return 'Village';
    if (cx === -1 && cz >= 2) return 'IndianRoad';
    if (cx <= -2 && cz <= -1) return cz <= -2 ? 'Mountain' : 'Forest';
    if (cx >= 1 && cz >= 1) return 'Residential';
    return 'Forest';
  }

  public sampleSurface(x: number, z: number): WorldSurfaceSample {
    const biome = this.getBiomeAt(x, z);
    const localX = ((x + CHUNK_SIZE / 2) % CHUNK_SIZE + CHUNK_SIZE) % CHUNK_SIZE - CHUNK_SIZE / 2;
    const localZ = ((z + CHUNK_SIZE / 2) % CHUNK_SIZE + CHUNK_SIZE) % CHUNK_SIZE - CHUNK_SIZE / 2;

    const isHighwayAxis = Math.abs(x) < HIGHWAY_WIDTH / 2 || Math.abs(z) < HIGHWAY_WIDTH / 2;
    const onRoadX = Math.abs(localX) < ROAD_WIDTH / 2;
    const onRoadZ = Math.abs(localZ) < ROAD_WIDTH / 2;
    const onRoad = isHighwayAxis || onRoadX || onRoadZ;

    // Terrain elevation
    let groundHeight = 0;
    if (biome === 'Mountain' && !onRoad) {
      groundHeight =
        Math.sin(x * 0.025) * Math.cos(z * 0.025) * 4.5 +
        Math.max(0, (-x - 350) * 0.03);
    }

    // Coastal bridge elevation
    if (x > 260 && x < 420 && Math.abs(z) < HIGHWAY_WIDTH / 2) {
      groundHeight = Math.sin(((x - 260) / 160) * Math.PI) * 3.2;
    }

    // Surface type
    let surface: SurfaceType = 'Grass';
    let bump = 0;

    if (onRoad) {
      surface = biome === 'Village' ? 'Dirt' : 'Asphalt';
      // Indian-style speed breakers every 80m on IndianRoad
      if (biome === 'IndianRoad' && Math.abs(Math.sin(z * 0.078)) > 0.996) {
        bump = 0.09;
      }
    } else if (biome === 'Coastal') {
      surface = x > 300 ? 'Sand' : 'Grass';
    } else if (biome === 'Forest' || biome === 'Mountain') {
      surface = Math.abs(localX) < 12 ? 'Dirt' : 'Gravel';
      bump = (Math.sin(x * 0.6) * Math.cos(z * 0.6)) * 0.04;
    } else if (biome === 'Village') {
      surface = 'Dirt';
      bump = (Math.sin(x * 0.5) * Math.cos(z * 0.5)) * 0.03;
    } else if (biome === 'City' || biome === 'Industrial') {
      surface = 'Concrete';
    }

    return { groundHeight, surface, biome, bump };
  }

  public update(playerX: number, playerZ: number, drawDistance: number, dt: number): void {
    this.signalTimer += dt;
    const pcx = Math.round(playerX / CHUNK_SIZE);
    const pcz = Math.round(playerZ / CHUNK_SIZE);
    const chunkRadius = Math.max(1, Math.min(3, Math.ceil(drawDistance / CHUNK_SIZE)));

    const needed = new Set<string>();
    for (let dx = -chunkRadius; dx <= chunkRadius; dx++) {
      for (let dz = -chunkRadius; dz <= chunkRadius; dz++) {
        const cx = pcx + dx;
        const cz = pcz + dz;
        const key = `${cx},${cz}`;
        needed.add(key);
        if (!this.chunks.has(key)) {
          const chunk = this.buildChunk(cx, cz);
          this.chunks.set(key, chunk);
          this.scene.add(chunk.group);
        }
      }
    }

    // Unload distant chunks
    for (const [key, chunk] of this.chunks.entries()) {
      if (!needed.has(key)) {
        this.scene.remove(chunk.group);
        this.disposeChunk(chunk);
        this.chunks.delete(key);
      }
    }

    // Update Traffic Signals (12-second cycle)
    const cycle = this.signalTimer % 12;
    const nsGreen = cycle < 5;
    const nsYellow = cycle >= 5 && cycle < 6;
    const ewGreen = cycle >= 6 && cycle < 11;
    const ewYellow = cycle >= 11;

    for (const chunk of this.chunks.values()) {
      for (const sig of chunk.signals) {
        sig.nsGreen = nsGreen;
        sig.nsYellow = nsYellow;
        sig.ewYellow = ewYellow;
        sig.lightNS[0].color.setHex(!nsGreen && !nsYellow ? 0xef4444 : 0x220000);
        sig.lightNS[1].color.setHex(nsYellow ? 0xf59e0b : 0x221100);
        sig.lightNS[2].color.setHex(nsGreen ? 0x22c55e : 0x002200);

        sig.lightEW[0].color.setHex(!ewGreen && !ewYellow ? 0xef4444 : 0x220000);
        sig.lightEW[1].color.setHex(ewYellow ? 0xf59e0b : 0x221100);
        sig.lightEW[2].color.setHex(ewGreen ? 0x22c55e : 0x002200);
      }
    }
  }

  public getActiveSignals(): TrafficSignalState[] {
    const out: TrafficSignalState[] = [];
    for (const c of this.chunks.values()) {
      out.push(...c.signals);
    }
    return out;
  }

  public resolveCollisions(
    x: number,
    z: number,
    radius: number
  ): { hit: boolean; nx: number; nz: number } {
    for (const chunk of this.chunks.values()) {
      for (const box of chunk.colliders) {
        const closestX = Math.max(box.minX, Math.min(x, box.maxX));
        const closestZ = Math.max(box.minZ, Math.min(z, box.maxZ));
        const dx = x - closestX;
        const dz = z - closestZ;
        const distSq = dx * dx + dz * dz;
        if (distSq < radius * radius) {
          const dist = Math.sqrt(distSq) || 0.01;
          return { hit: true, nx: dx / dist, nz: dz / dist };
        }
      }
    }
    return { hit: false, nx: 0, nz: 0 };
  }

  private buildChunk(cx: number, cz: number): WorldChunk {
    const group = new THREE.Group();
    const ox = cx * CHUNK_SIZE;
    const oz = cz * CHUNK_SIZE;
    group.position.set(ox, 0, oz);

    const colliders: ColliderBox[] = [];
    const signals: TrafficSignalState[] = [];
    const biome = this.getBiomeAt(ox, oz);

    // 1. Ground Plane
    const groundType =
      biome === 'Coastal'
        ? 'Sand'
        : biome === 'City' || biome === 'Industrial'
          ? 'Concrete'
          : biome === 'Village'
            ? 'Dirt'
            : 'Grass';
    const groundMat = new THREE.MeshStandardMaterial({
      map: ProceduralTextures.getGroundTexture(groundType),
      roughness: 0.92,
    });
    // Don't draw solid ground over deep ocean past x=300
    if (!(biome === 'Coastal' && cx >= 2)) {
      const ground = new THREE.Mesh(
        new THREE.PlaneGeometry(CHUNK_SIZE, CHUNK_SIZE),
        groundMat
      );
      ground.rotation.x = -Math.PI / 2;
      ground.position.y = -0.02;
      ground.receiveShadow = true;
      group.add(ground);
    }

    // 2. Interconnected Roads (NS & EW through chunk center)
    const isHighwayZ = cx === 0;
    const isHighwayX = cz === 0;
    const wZ = isHighwayZ ? HIGHWAY_WIDTH : ROAD_WIDTH;
    const wX = isHighwayX ? HIGHWAY_WIDTH : ROAD_WIDTH;

    const roadZ = new THREE.Mesh(
      new THREE.PlaneGeometry(wZ, CHUNK_SIZE),
      this.asphaltMat
    );
    roadZ.rotation.x = -Math.PI / 2;
    roadZ.position.y = 0.01;
    roadZ.receiveShadow = true;
    group.add(roadZ);

    const roadX = new THREE.Mesh(
      new THREE.PlaneGeometry(CHUNK_SIZE, wX),
      this.asphaltMat
    );
    roadX.rotation.x = -Math.PI / 2;
    roadX.position.y = 0.012;
    roadX.receiveShadow = true;
    group.add(roadX);

    // Road Markings (center dashed lines)
    for (let i = -CHUNK_SIZE / 2 + 12; i < CHUNK_SIZE / 2; i += 14) {
      if (Math.abs(i) < 12) continue; // skip intersection
      const dashZ = new THREE.Mesh(
        new THREE.PlaneGeometry(0.22, 6),
        isHighwayZ ? this.yellowLineMat : this.roadLineMat
      );
      dashZ.rotation.x = -Math.PI / 2;
      dashZ.position.set(0, 0.02, i);
      group.add(dashZ);

      const dashX = new THREE.Mesh(
        new THREE.PlaneGeometry(6, 0.22),
        isHighwayX ? this.yellowLineMat : this.roadLineMat
      );
      dashX.rotation.x = -Math.PI / 2;
      dashX.position.set(i, 0.02, 0);
      group.add(dashX);
    }

    // 3. Special Landmarks & Structures
    if (cx === 1 && cz === 0) {
      // Roundabout Island
      const island = new THREE.Mesh(
        new THREE.CylinderGeometry(8.5, 9, 0.4, 24),
        new THREE.MeshStandardMaterial({ color: 0x3b6e3c })
      );
      island.position.set(0, 0.2, 0);
      group.add(island);
      colliders.push({ minX: ox - 8, maxX: ox + 8, minZ: oz - 8, maxZ: oz + 8 });
    }

    // Toll Plaza at (0, -320) -> cx=0, cz=-2
    if (cx === 0 && cz === -2) {
      const canopy = new THREE.Mesh(
        new THREE.BoxGeometry(24, 1.2, 8),
        new THREE.MeshStandardMaterial({ color: 0x1d4ed8 })
      );
      canopy.position.set(0, 5.2, 0);
      group.add(canopy);
      for (const px of [-10, 0, 10]) {
        const booth = new THREE.Mesh(
          new THREE.BoxGeometry(1.8, 4.8, 4),
          new THREE.MeshStandardMaterial({ color: 0xe2e8f0 })
        );
        booth.position.set(px, 2.4, 0);
        group.add(booth);
        colliders.push({
          minX: ox + px - 1,
          maxX: ox + px + 1,
          minZ: oz - 2,
          maxZ: oz + 2,
        });
      }
    }

    // Mountain Tunnel at (-320, -160) -> cx=-2, cz=-1
    if (cx === -2 && cz === -1) {
      const tunnelMat = new THREE.MeshStandardMaterial({ color: 0x4b5563, roughness: 0.9 });
      const archTop = new THREE.Mesh(new THREE.BoxGeometry(18, 3, 46), tunnelMat);
      archTop.position.set(0, 6.5, 0);
      group.add(archTop);
      for (const side of [-9.5, 9.5]) {
        const wall = new THREE.Mesh(new THREE.BoxGeometry(2, 6, 46), tunnelMat);
        wall.position.set(side, 3, 0);
        group.add(wall);
        colliders.push({
          minX: ox + side - 1,
          maxX: ox + side + 1,
          minZ: oz - 23,
          maxZ: oz + 23,
        });
      }
    }

    // City Landmarks: Garage, Dealership, Petrol Pump, EV Charger
    if (cx === 0 && cz === 0) {
      this.addServiceStation(group, 38, 36, 'GARAGE', 0x2563eb, colliders, ox, oz);
      this.addServiceStation(group, -40, 36, 'DEALERSHIP', 0x7c3aed, colliders, ox, oz);
      this.addServiceStation(group, 24, -48, 'FUEL', 0xd97706, colliders, ox, oz);
      this.addServiceStation(group, -24, -48, 'EV CHARGE', 0x10b981, colliders, ox, oz);
    }

    // Traffic Signals in City intersections
    if (biome === 'City' || biome === 'Residential') {
      const sig = this.createTrafficSignal(group, 9, 9, ox, oz);
      signals.push(sig);
    }

    // 4. Buildings / Trees / Props in the 4 quadrants of the chunk
    const seedBase = Math.abs(cx * 73856093 ^ cz * 19349663);
    const quadrants: [number, number][] = [
      [-42, -42],
      [42, -42],
      [-42, 42],
      [42, 42],
    ];

    quadrants.forEach(([qx, qz], idx) => {
      if (cx === 0 && cz === 0) return; // keep central plaza stations unobstructed
      const hRand = ((seedBase + idx * 97) % 100) / 100;

      if (biome === 'City') {
        const h = 18 + hRand * 42;
        const w = 24 + (idx % 2) * 8;
        const bldg = new THREE.Mesh(
          new THREE.BoxGeometry(w, h, w),
          this.buildingMats[idx % this.buildingMats.length]
        );
        bldg.position.set(qx, h / 2, qz);
        bldg.castShadow = true;
        bldg.receiveShadow = true;
        group.add(bldg);
        colliders.push({
          minX: ox + qx - w / 2,
          maxX: ox + qx + w / 2,
          minZ: oz + qz - w / 2,
          maxZ: oz + qz + w / 2,
        });
      } else if (biome === 'Residential' || biome === 'Village' || biome === 'IndianRoad') {
        const h = biome === 'Village' ? 4.2 : 7.5;
        const color =
          biome === 'IndianRoad'
            ? [0xf59e0b, 0xec4899, 0x06b6d4, 0x84cc16][idx % 4]
            : 0xcbd5e1;
        const house = new THREE.Mesh(
          new THREE.BoxGeometry(16, h, 14),
          new THREE.MeshStandardMaterial({ color, roughness: 0.8 })
        );
        house.position.set(qx, h / 2, qz);
        house.castShadow = true;
        group.add(house);
        colliders.push({
          minX: ox + qx - 8,
          maxX: ox + qx + 8,
          minZ: oz + qz - 7,
          maxZ: oz + qz + 7,
        });
      } else if (biome === 'Industrial') {
        const wh = new THREE.Mesh(
          new THREE.BoxGeometry(28, 10, 20),
          new THREE.MeshStandardMaterial({ color: 0x475569, roughness: 0.7 })
        );
        wh.position.set(qx, 5, qz);
        wh.castShadow = true;
        group.add(wh);
        colliders.push({
          minX: ox + qx - 14,
          maxX: ox + qx + 14,
          minZ: oz + qz - 10,
          maxZ: oz + qz + 10,
        });
      } else if (biome === 'Forest' || biome === 'Mountain') {
        // Instanced Trees (low draw calls for GTX 1650!)
        const trunkMat = new THREE.MeshStandardMaterial({ color: 0x5c4033 });
        const leafMat = new THREE.MeshStandardMaterial({ color: 0x2d6a4f });
        for (let t = 0; t < 4; t++) {
          const tx = qx + ((t % 2) * 16 - 8);
          const tz = qz + (Math.floor(t / 2) * 16 - 8);
          const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.4, 0.55, 3, 6), trunkMat);
          trunk.position.set(tx, 1.5, tz);
          group.add(trunk);
          const crown = new THREE.Mesh(new THREE.ConeGeometry(3.2, 7.5, 7), leafMat);
          crown.position.set(tx, 6.2, tz);
          crown.castShadow = true;
          group.add(crown);
          colliders.push({
            minX: ox + tx - 0.8,
            maxX: ox + tx + 0.8,
            minZ: oz + tz - 0.8,
            maxZ: oz + tz + 0.8,
          });
        }
      }
    });

    return { key: `${cx},${cz}`, cx, cz, group, colliders, signals };
  }

  private addServiceStation(
    group: THREE.Group,
    lx: number,
    lz: number,
    _label: string,
    accentHex: number,
    colliders: ColliderBox[],
    ox: number,
    oz: number
  ): void {
    const canopy = new THREE.Mesh(
      new THREE.BoxGeometry(12, 0.6, 8),
      new THREE.MeshStandardMaterial({ color: accentHex, roughness: 0.4 })
    );
    canopy.position.set(lx, 4.2, lz);
    group.add(canopy);

    const kiosk = new THREE.Mesh(
      new THREE.BoxGeometry(4, 3.8, 3),
      new THREE.MeshStandardMaterial({ color: 0x1e293b })
    );
    kiosk.position.set(lx, 1.9, lz - 2);
    group.add(kiosk);
    colliders.push({
      minX: ox + lx - 2,
      maxX: ox + lx + 2,
      minZ: oz + lz - 3.5,
      maxZ: oz + lz - 0.5,
    });

    // Glowing ground pad
    const pad = new THREE.Mesh(
      new THREE.RingGeometry(2.6, 3.2, 24),
      new THREE.MeshBasicMaterial({ color: accentHex, side: THREE.DoubleSide })
    );
    pad.rotation.x = -Math.PI / 2;
    pad.position.set(lx, 0.04, lz + 2.2);
    group.add(pad);
  }

  private createTrafficSignal(
    group: THREE.Group,
    lx: number,
    lz: number,
    ox: number,
    oz: number
  ): TrafficSignalState {
    const pole = new THREE.Mesh(
      new THREE.CylinderGeometry(0.12, 0.15, 5.2, 8),
      new THREE.MeshStandardMaterial({ color: 0x1e293b })
    );
    pole.position.set(lx, 2.6, lz);
    group.add(pole);

    const box = new THREE.Mesh(
      new THREE.BoxGeometry(0.6, 1.4, 0.6),
      new THREE.MeshStandardMaterial({ color: 0x111827 })
    );
    box.position.set(lx, 4.6, lz);
    group.add(box);

    const lightNS: THREE.MeshBasicMaterial[] = [];
    const lightEW: THREE.MeshBasicMaterial[] = [];
    const yOffsets = [5.0, 4.6, 4.2];
    for (let i = 0; i < 3; i++) {
      const mNS = new THREE.MeshBasicMaterial({ color: 0x220000 });
      const bulbNS = new THREE.Mesh(new THREE.SphereGeometry(0.12, 8, 8), mNS);
      bulbNS.position.set(lx, yOffsets[i], lz + 0.32);
      group.add(bulbNS);
      lightNS.push(mNS);

      const mEW = new THREE.MeshBasicMaterial({ color: 0x220000 });
      const bulbEW = new THREE.Mesh(new THREE.SphereGeometry(0.12, 8, 8), mEW);
      bulbEW.position.set(lx + 0.32, yOffsets[i], lz);
      group.add(bulbEW);
      lightEW.push(mEW);
    }

    return {
      x: ox + lx,
      z: oz + lz,
      nsGreen: true,
      nsYellow: false,
      ewYellow: false,
      lightNS,
      lightEW,
    };
  }

  private disposeChunk(chunk: WorldChunk): void {
    chunk.group.traverse((obj) => {
      if (obj instanceof THREE.Mesh) {
        obj.geometry.dispose();
        if (
          obj.material !== this.asphaltMat &&
          obj.material !== this.roadLineMat &&
          obj.material !== this.yellowLineMat &&
          !this.buildingMats.includes(obj.material as THREE.MeshStandardMaterial)
        ) {
          if (Array.isArray(obj.material)) {
            obj.material.forEach((m) => m.dispose());
          } else {
            obj.material.dispose();
          }
        }
      }
    });
  }
}
