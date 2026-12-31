import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

export type VehicleAssetResult =
  | { loaded: true; root: THREE.Group }
  | { loaded: false; root: null };

export class VehicleAssetLoader {
  public static async tryLoad(
    vehicleId: string,
    baseUrl: string = './assets/vehicles'
  ): Promise<VehicleAssetResult> {
    const url = `${baseUrl.replace(/\/$/, '')}/${encodeURIComponent(vehicleId)}.glb`;

    try {
      const response = await fetch(url, { method: 'HEAD' });
      if (!response.ok) {
        return { loaded: false, root: null };
      }

      const gltf = await new GLTFLoader().loadAsync(url);
      const root = gltf.scene;
      root.name = `vehicle_asset_${vehicleId}`;
      root.traverse((object) => {
        if (object instanceof THREE.Mesh) {
          object.castShadow = true;
          object.receiveShadow = true;
        }
      });
      return { loaded: true, root };
    } catch {
      return { loaded: false, root: null };
    }
  }
}
