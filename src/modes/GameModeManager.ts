import * as THREE from 'three';
import { GameModeType, VehiclePhysicsState } from '@/types/game';

export interface ModeStatus {
  mode: GameModeType;
  label: string;
  objectiveText: string;
  timerSec: number;
  bestTimeSec: number | null;
  checkpointIndex: number;
  totalCheckpoints: number;
  completed: boolean;
}

const RACE_CHECKPOINTS: Array<{ x: number; z: number }> = [
  { x: 0, z: -80 },
  { x: 0, z: -160 },
  { x: 160, z: -160 },
  { x: 160, z: 0 },
  { x: 160, z: 160 },
  { x: 0, z: 160 },
  { x: 0, z: 0 },
];

const PARKING_BAY = { x: 160, z: 160, radius: 3.4 };

export class GameModeManager {
  public currentMode: GameModeType = 'FreeRoam';
  private scene: THREE.Scene;
  private markerMesh: THREE.Mesh;
  private checkpointIndex = 0;
  private timerSec = 0;
  private bestRaceTime: number | null = null;
  private completed = false;
  private parkingHoldSec = 0;

  constructor(scene: THREE.Scene) {
    this.scene = scene;
    const geo = new THREE.TorusGeometry(4.5, 0.25, 10, 32);
    const mat = new THREE.MeshBasicMaterial({
      color: 0x38bdf8,
      transparent: true,
      opacity: 0.85,
    });
    this.markerMesh = new THREE.Mesh(geo, mat);
    this.markerMesh.rotation.x = Math.PI / 2;
    this.markerMesh.visible = false;
    this.scene.add(this.markerMesh);
  }

  public getSpawnForMode(mode: GameModeType): { x: number; y: number; z: number; heading: number } {
    switch (mode) {
      case 'Highway':
        return { x: 4, y: 0, z: -200, heading: 0 };
      case 'OffRoad':
        return { x: -320, y: 0, z: -140, heading: Math.PI / 2 };
      case 'Racing':
        return { x: 0, y: 0, z: -10, heading: 0 };
      case 'Parking':
        return { x: 160, y: 0, z: 135, heading: Math.PI };
      default:
        return { x: 4, y: 0, z: 12, heading: 0 };
    }
  }

  public setMode(mode: GameModeType): void {
    this.currentMode = mode;
    this.checkpointIndex = 0;
    this.timerSec = 0;
    this.completed = false;
    this.parkingHoldSec = 0;

    if (mode === 'Racing') {
      this.markerMesh.visible = true;
      (this.markerMesh.material as THREE.MeshBasicMaterial).color.setHex(0x38bdf8);
      const cp = RACE_CHECKPOINTS[0];
      this.markerMesh.position.set(cp.x, 0.3, cp.z);
    } else if (mode === 'Parking') {
      this.markerMesh.visible = true;
      (this.markerMesh.material as THREE.MeshBasicMaterial).color.setHex(0x22c55e);
      this.markerMesh.position.set(PARKING_BAY.x, 0.2, PARKING_BAY.z);
    } else {
      this.markerMesh.visible = false;
    }
  }

  public update(dt: number, state: VehiclePhysicsState): ModeStatus {
    if (this.currentMode === 'Racing' && !this.completed) {
      this.timerSec += dt;
      const cp = RACE_CHECKPOINTS[this.checkpointIndex];
      const dist = Math.hypot(state.position.x - cp.x, state.position.z - cp.z);
      if (dist < 10) {
        this.checkpointIndex++;
        if (this.checkpointIndex >= RACE_CHECKPOINTS.length) {
          this.completed = true;
          this.markerMesh.visible = false;
          if (this.bestRaceTime === null || this.timerSec < this.bestRaceTime) {
            this.bestRaceTime = this.timerSec;
          }
        } else {
          const next = RACE_CHECKPOINTS[this.checkpointIndex];
          this.markerMesh.position.set(next.x, 0.3, next.z);
        }
      }
    } else if (this.currentMode === 'Parking' && !this.completed) {
      this.timerSec += dt;
      const dist = Math.hypot(
        state.position.x - PARKING_BAY.x,
        state.position.z - PARKING_BAY.z
      );
      if (dist < PARKING_BAY.radius && state.speedKmh < 2.0) {
        this.parkingHoldSec += dt;
        if (this.parkingHoldSec >= 1.5) {
          this.completed = true;
          this.markerMesh.visible = false;
        }
      } else {
        this.parkingHoldSec = Math.max(0, this.parkingHoldSec - dt);
      }
    }

    const objectiveMap: Record<GameModeType, string> = {
      FreeRoam: 'Explore the open world freely with no restrictions.',
      Realistic: 'Realistic fuel, damage, and traffic rules active.',
      Highway: 'Cruise the multi-lane expressway & toll plaza.',
      OffRoad: 'Conquer mountain trails, dirt & forest terrain.',
      TestDrive: 'Evaluate vehicle acceleration, braking & top speed.',
      Racing: this.completed
        ? `Circuit Complete in ${this.timerSec.toFixed(1)}s!`
        : `Checkpoint ${this.checkpointIndex + 1}/${RACE_CHECKPOINTS.length} (${this.timerSec.toFixed(1)}s)`,
      Parking: this.completed
        ? `Parked cleanly in ${this.timerSec.toFixed(1)}s!`
        : 'Pull into the green parking bay and come to a full stop.',
      Sandbox: 'Unrestricted sandbox: instant weather, time & all cars.',
    };

    return {
      mode: this.currentMode,
      label: this.currentMode,
      objectiveText: objectiveMap[this.currentMode],
      timerSec: this.timerSec,
      bestTimeSec: this.bestRaceTime,
      checkpointIndex: this.checkpointIndex,
      totalCheckpoints: RACE_CHECKPOINTS.length,
      completed: this.completed,
    };
  }
}
