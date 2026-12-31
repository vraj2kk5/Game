import * as THREE from 'three';
import { CameraMode, GraphicsSettings, VehiclePhysicsState } from '@/types/game';
import { BuiltVehicle } from '@/vehicles/VehicleBuilder';

const CAMERA_ORDER: CameraMode[] = [
  'ThirdPerson',
  'FirstPerson',
  'Dashboard',
  'Bonnet',
  'Cinematic',
  'Free',
  'RearView',
];

export class CameraManager {
  public mainCamera: THREE.PerspectiveCamera;
  public mode: CameraMode = 'ThirdPerson';

  private currentPos = new THREE.Vector3(0, 3, 8);
  private currentLook = new THREE.Vector3(0, 1, 0);
  private yawOffset = 0;
  private pitchOffset = 0.12;
  private freeDistance = 7.5;
  private cinematicAngle = 0;

  // Mirror RenderTargets & Cameras
  public rearMirrorTarget: THREE.WebGLRenderTarget | null = null;
  public leftMirrorTarget: THREE.WebGLRenderTarget | null = null;
  public rightMirrorTarget: THREE.WebGLRenderTarget | null = null;
  private rearMirrorCam: THREE.PerspectiveCamera;
  private leftMirrorCam: THREE.PerspectiveCamera;
  private rightMirrorCam: THREE.PerspectiveCamera;
  private mirrorFrame = 0;

  constructor(aspect: number) {
    this.mainCamera = new THREE.PerspectiveCamera(65, aspect, 0.08, 650);
    this.rearMirrorCam = new THREE.PerspectiveCamera(50, 3.2, 0.2, 160);
    this.leftMirrorCam = new THREE.PerspectiveCamera(45, 1.7, 0.2, 140);
    this.rightMirrorCam = new THREE.PerspectiveCamera(45, 1.7, 0.2, 140);
    this.configureMirrors('Medium');
  }

  public configureMirrors(quality: GraphicsSettings['mirrorQuality']): void {
    this.rearMirrorTarget?.dispose();
    this.leftMirrorTarget?.dispose();
    this.rightMirrorTarget?.dispose();

    if (quality === 'Off') {
      this.rearMirrorTarget = null;
      this.leftMirrorTarget = null;
      this.rightMirrorTarget = null;
      return;
    }

    const res = quality === 'High' ? 256 : quality === 'Medium' ? 160 : 96;
    this.rearMirrorTarget = new THREE.WebGLRenderTarget(res * 2, res);
    this.leftMirrorTarget = new THREE.WebGLRenderTarget(res, Math.round(res * 0.65));
    this.rightMirrorTarget = new THREE.WebGLRenderTarget(res, Math.round(res * 0.65));
  }

  public nextMode(): CameraMode {
    const idx = (CAMERA_ORDER.indexOf(this.mode) + 1) % CAMERA_ORDER.length;
    this.mode = CAMERA_ORDER[idx];
    this.yawOffset = 0;
    this.pitchOffset = this.mode === 'ThirdPerson' ? 0.14 : 0;
    return this.mode;
  }

  public prevMode(): CameraMode {
    const idx =
      (CAMERA_ORDER.indexOf(this.mode) - 1 + CAMERA_ORDER.length) %
      CAMERA_ORDER.length;
    this.mode = CAMERA_ORDER[idx];
    this.yawOffset = 0;
    this.pitchOffset = this.mode === 'ThirdPerson' ? 0.14 : 0;
    return this.mode;
  }

  public setMode(mode: CameraMode): void {
    this.mode = mode;
    this.yawOffset = 0;
    this.pitchOffset = mode === 'ThirdPerson' ? 0.14 : 0;
  }

  public isInteriorCamera(): boolean {
    return this.mode === 'FirstPerson' || this.mode === 'Dashboard';
  }

  public applyMouseLook(dx: number, dy: number, wheel: number, invertY: boolean): void {
    this.yawOffset -= dx * 0.005;
    this.pitchOffset += (invertY ? -1 : 1) * dy * 0.004;
    this.pitchOffset = Math.max(-0.5, Math.min(0.9, this.pitchOffset));
    if (wheel !== 0) {
      this.freeDistance = Math.max(3.5, Math.min(18, this.freeDistance + wheel * 0.005));
    }
  }

  public update(
    dt: number,
    state: VehiclePhysicsState,
    built: BuiltVehicle,
    elapsedTime: number
  ): void {
    const vehicleQuat = new THREE.Quaternion().setFromEuler(
      new THREE.Euler(state.pitch, state.heading, state.roll, 'YXZ')
    );
    const vehiclePos = new THREE.Vector3(
      state.position.x,
      state.position.y,
      state.position.z
    );

    // Dynamic FOV with speed
    const targetFov =
      this.mode === 'FirstPerson'
        ? 68 + Math.min(12, state.speedKmh * 0.04)
        : 62 + Math.min(18, state.speedKmh * 0.06);
    this.mainCamera.fov += (targetFov - this.mainCamera.fov) * Math.min(1, 8 * dt);
    this.mainCamera.updateProjectionMatrix();

    if (this.mode === 'FirstPerson' || this.mode === 'Dashboard') {
      const localEye =
        this.mode === 'FirstPerson' ? built.driverHeadPos : built.dashCamPos;
      const worldEye = localEye.clone().applyQuaternion(vehicleQuat).add(vehiclePos);

      const lookDir = new THREE.Vector3(
        Math.sin(this.yawOffset) * -1,
        -this.pitchOffset * 0.4,
        -Math.cos(this.yawOffset)
      )
        .normalize()
        .applyQuaternion(vehicleQuat);

      this.mainCamera.position.copy(worldEye);
      this.mainCamera.lookAt(worldEye.clone().add(lookDir.multiplyScalar(15)));
      return;
    }

    if (this.mode === 'Bonnet') {
      const worldEye = built.bonnetCamPos
        .clone()
        .applyQuaternion(vehicleQuat)
        .add(vehiclePos);
      const lookDir = new THREE.Vector3(0, -0.04, -1).applyQuaternion(vehicleQuat);
      this.mainCamera.position.copy(worldEye);
      this.mainCamera.lookAt(worldEye.clone().add(lookDir.multiplyScalar(20)));
      return;
    }

    if (this.mode === 'RearView') {
      const localEye = new THREE.Vector3(0, 1.45, 2.5);
      const worldEye = localEye.applyQuaternion(vehicleQuat).add(vehiclePos);
      const lookDir = new THREE.Vector3(0, -0.08, 1).applyQuaternion(vehicleQuat);
      this.mainCamera.position.copy(worldEye);
      this.mainCamera.lookAt(worldEye.clone().add(lookDir.multiplyScalar(18)));
      return;
    }

    if (this.mode === 'Cinematic') {
      this.cinematicAngle += dt * 0.22;
      const r = 7.2;
      const desiredPos = new THREE.Vector3(
        vehiclePos.x + Math.sin(this.cinematicAngle) * r,
        vehiclePos.y + 2.3 + Math.sin(elapsedTime * 0.6) * 0.5,
        vehiclePos.z + Math.cos(this.cinematicAngle) * r
      );
      this.currentPos.lerp(desiredPos, Math.min(1, 5 * dt));
      this.currentLook.lerp(
        new THREE.Vector3(vehiclePos.x, vehiclePos.y + 0.9, vehiclePos.z),
        Math.min(1, 8 * dt)
      );
      this.mainCamera.position.copy(this.currentPos);
      this.mainCamera.lookAt(this.currentLook);
      return;
    }

    if (this.mode === 'Free') {
      const desiredPos = new THREE.Vector3(
        vehiclePos.x + Math.sin(state.heading + this.yawOffset) * this.freeDistance,
        vehiclePos.y + 1.8 + this.pitchOffset * 5,
        vehiclePos.z + Math.cos(state.heading + this.yawOffset) * this.freeDistance
      );
      this.currentPos.lerp(desiredPos, Math.min(1, 10 * dt));
      this.mainCamera.position.copy(this.currentPos);
      this.mainCamera.lookAt(vehiclePos.x, vehiclePos.y + 0.8, vehiclePos.z);
      return;
    }

    // Default: ThirdPerson Chase Camera
    const dist = 6.2 + Math.min(2.2, state.speedKmh * 0.008);
    const height = 2.15 + this.pitchOffset * 2.5;
    const totalYaw = state.heading + this.yawOffset;
    const desiredPos = new THREE.Vector3(
      vehiclePos.x + Math.sin(totalYaw) * dist,
      vehiclePos.y + height,
      vehiclePos.z + Math.cos(totalYaw) * dist
    );
    const desiredLook = new THREE.Vector3(
      vehiclePos.x - Math.sin(state.heading) * 3.5,
      vehiclePos.y + 0.95,
      vehiclePos.z - Math.cos(state.heading) * 3.5
    );

    this.currentPos.lerp(desiredPos, Math.min(1, 9 * dt));
    this.currentLook.lerp(desiredLook, Math.min(1, 12 * dt));
    this.mainCamera.position.copy(this.currentPos);
    this.mainCamera.lookAt(this.currentLook);
  }

  public renderMirrors(
    renderer: THREE.WebGLRenderer,
    scene: THREE.Scene,
    state: VehiclePhysicsState,
    built: BuiltVehicle
  ): void {
    if (!this.isInteriorCamera() || !this.rearMirrorTarget) return;

    // Render mirrors every 2nd frame for GTX 1650 performance
    this.mirrorFrame++;
    if (this.mirrorFrame % 2 !== 0) return;

    const vehicleQuat = new THREE.Quaternion().setFromEuler(
      new THREE.Euler(state.pitch, state.heading, state.roll, 'YXZ')
    );
    const vehiclePos = new THREE.Vector3(
      state.position.x,
      state.position.y,
      state.position.z
    );

    const prevTarget = renderer.getRenderTarget();
    // Hide vehicle root briefly so mirrors don't clip interior roof
    built.root.visible = false;

    // Rear-view mirror
    const rearPos = new THREE.Vector3(0, 1.35, 1.4).applyQuaternion(vehicleQuat).add(vehiclePos);
    const rearLook = new THREE.Vector3(0, 1.2, 20).applyQuaternion(vehicleQuat).add(vehiclePos);
    this.rearMirrorCam.position.copy(rearPos);
    this.rearMirrorCam.lookAt(rearLook);
    renderer.setRenderTarget(this.rearMirrorTarget);
    renderer.render(scene, this.rearMirrorCam);

    // Left mirror
    if (this.leftMirrorTarget) {
      const lPos = new THREE.Vector3(-1.05, 1.05, -0.3).applyQuaternion(vehicleQuat).add(vehiclePos);
      const lLook = new THREE.Vector3(-2.4, 0.9, 14).applyQuaternion(vehicleQuat).add(vehiclePos);
      this.leftMirrorCam.position.copy(lPos);
      this.leftMirrorCam.lookAt(lLook);
      renderer.setRenderTarget(this.leftMirrorTarget);
      renderer.render(scene, this.leftMirrorCam);
    }

    // Right mirror
    if (this.rightMirrorTarget) {
      const rPos = new THREE.Vector3(1.05, 1.05, -0.3).applyQuaternion(vehicleQuat).add(vehiclePos);
      const rLook = new THREE.Vector3(2.4, 0.9, 14).applyQuaternion(vehicleQuat).add(vehiclePos);
      this.rightMirrorCam.position.copy(rPos);
      this.rightMirrorCam.lookAt(rLook);
      renderer.setRenderTarget(this.rightMirrorTarget);
      renderer.render(scene, this.rightMirrorCam);
    }

    built.root.visible = true;
    renderer.setRenderTarget(prevTarget);
  }

  public resize(aspect: number): void {
    this.mainCamera.aspect = aspect;
    this.mainCamera.updateProjectionMatrix();
  }
}
