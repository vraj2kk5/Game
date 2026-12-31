import * as THREE from 'three';
import {
  VehicleCustomization,
  VehiclePhysicsState,
  VehicleSpec,
} from '@/types/game';
import {
  DashboardDisplayRenderer,
  ProceduralTextures,
} from '@/utils/ProceduralTextures';

export interface BuiltVehicle {
  root: THREE.Group;
  chassisGroup: THREE.Group;
  wheelPivots: THREE.Group[]; // FL, FR, RL, RR
  wheelMeshes: THREE.Group[];
  steeringWheel: THREE.Group;
  throttlePedal: THREE.Mesh;
  brakePedal: THREE.Mesh;
  clutchPedal: THREE.Mesh;
  handbrakeLever: THREE.Group;
  wiperLeft: THREE.Group;
  wiperRight: THREE.Group;
  headlightSpots: THREE.SpotLight[];
  headlightMeshes: THREE.Mesh[];
  taillightMeshes: THREE.Mesh[];
  brakeLightMeshes: THREE.Mesh[];
  leftIndicatorMeshes: THREE.Mesh[];
  rightIndicatorMeshes: THREE.Mesh[];
  reverseLightMeshes: THREE.Mesh[];
  rearMirrorMesh: THREE.Mesh;
  leftMirrorMesh: THREE.Mesh;
  rightMirrorMesh: THREE.Mesh;
  dashboardRenderer: DashboardDisplayRenderer;
  interiorAmbientLight: THREE.PointLight;
  driverHeadPos: THREE.Vector3;
  dashCamPos: THREE.Vector3;
  bonnetCamPos: THREE.Vector3;
  dispose: () => void;
}

export class VehicleBuilder {
  public static build(
    spec: VehicleSpec,
    custom: VehicleCustomization,
    rearMirrorTex: THREE.Texture | null,
    leftMirrorTex: THREE.Texture | null,
    rightMirrorTex: THREE.Texture | null
  ): BuiltVehicle {
    const root = new THREE.Group();
    const chassisGroup = new THREE.Group();
    root.add(chassisGroup);

    const d = spec.dimensions;
    const halfL = d.length / 2;
    const halfW = d.width / 2;
    const groundOffset = d.groundClearance + custom.rideHeightOffset;

    // Materials
    const paintMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(custom.bodyColor),
      metalness: custom.finish === 'Metallic' ? 0.65 : custom.finish === 'Gloss' ? 0.25 : 0.1,
      roughness: custom.finish === 'Matte' ? 0.72 : custom.finish === 'Metallic' ? 0.22 : 0.15,
    });

    const darkTrimMat = new THREE.MeshStandardMaterial({
      color: 0x1a1d22,
      metalness: 0.2,
      roughness: 0.65,
    });

    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0x111820,
      transparent: true,
      opacity: Math.min(0.88, 0.28 + custom.windowTint * 0.6),
      roughness: 0.08,
      metalness: 0.1,
      side: THREE.DoubleSide,
    });

    const isSuvOrHatch =
      spec.category === 'SUV' ||
      spec.category === 'Off-Road' ||
      spec.category === 'Hatchback';
    const isSupercar = spec.category === 'Supercar';

    const bodyH = isSupercar ? d.height * 0.42 : d.height * 0.46;
    const cabinH = d.height - bodyH - d.groundClearance;
    const bodyY = groundOffset + bodyH / 2;

    // 1. Main Lower Body
    const lowerWidth = custom.bodyKit === 'Widebody' ? d.width + 0.12 : d.width;
    const lowerGeo = new THREE.BoxGeometry(lowerWidth, bodyH, d.length);
    const lowerBody = new THREE.Mesh(lowerGeo, paintMat);
    lowerBody.position.set(0, bodyY, 0);
    lowerBody.castShadow = true;
    lowerBody.receiveShadow = true;
    chassisGroup.add(lowerBody);

    // Sloped Hood
    const hoodLen = isSupercar ? d.length * 0.34 : d.length * 0.3;
    const hoodGeo = new THREE.BoxGeometry(lowerWidth * 0.94, bodyH * 0.22, hoodLen);
    const hood = new THREE.Mesh(hoodGeo, paintMat);
    hood.position.set(0, groundOffset + bodyH + 0.02, -halfL + hoodLen / 2 + 0.08);
    hood.rotation.x = 0.08;
    hood.castShadow = true;
    chassisGroup.add(hood);

    // Decals
    if (custom.decal === 'RacingStripes') {
      const stripeMat = new THREE.MeshStandardMaterial({
        color: custom.bodyColor === '#f8f9fa' ? 0x111111 : 0xf8f9fa,
        roughness: 0.3,
      });
      for (const offset of [-0.14, 0.14]) {
        const sMesh = new THREE.Mesh(
          new THREE.BoxGeometry(0.12, 0.015, d.length * 0.96),
          stripeMat
        );
        sMesh.position.set(offset, groundOffset + bodyH + 0.06, 0);
        chassisGroup.add(sMesh);
      }
    } else if (custom.decal === 'SideStripe') {
      const stripeMat = new THREE.MeshStandardMaterial({ color: 0xf59e0b, roughness: 0.3 });
      for (const side of [-1, 1]) {
        const sMesh = new THREE.Mesh(
          new THREE.BoxGeometry(0.02, 0.08, d.length * 0.7),
          stripeMat
        );
        sMesh.position.set(side * (lowerWidth / 2 + 0.005), bodyY, 0);
        chassisGroup.add(sMesh);
      }
    }

    // 2. Cabin Roof & Pillars (hollow cabin so first-person view works cleanly!)
    const cabinLen = isSuvOrHatch ? d.length * 0.56 : d.length * 0.44;
    const cabinZ = isSupercar ? 0.1 : 0.18;
    const cabinW = d.width * 0.86;
    const roofY = groundOffset + bodyH + cabinH;

    // Roof
    const roof = new THREE.Mesh(
      new THREE.BoxGeometry(cabinW, 0.05, cabinLen),
      paintMat
    );
    roof.position.set(0, roofY, cabinZ);
    roof.castShadow = true;
    chassisGroup.add(roof);

    // 4 Pillars (A-pillars front, C-pillars rear)
    const pillarGeo = new THREE.BoxGeometry(0.06, cabinH + 0.06, 0.07);
    const frontPillarZ = cabinZ - cabinLen / 2 + 0.04;
    const rearPillarZ = cabinZ + cabinLen / 2 - 0.04;

    for (const side of [-1, 1]) {
      const aPillar = new THREE.Mesh(pillarGeo, darkTrimMat);
      aPillar.position.set(side * (cabinW / 2 - 0.03), groundOffset + bodyH + cabinH / 2, frontPillarZ - 0.12);
      aPillar.rotation.x = -0.38;
      chassisGroup.add(aPillar);

      const cPillar = new THREE.Mesh(pillarGeo, paintMat);
      cPillar.position.set(side * (cabinW / 2 - 0.03), groundOffset + bodyH + cabinH / 2, rearPillarZ + 0.1);
      cPillar.rotation.x = isSuvOrHatch ? 0.15 : 0.45;
      chassisGroup.add(cPillar);
    }

    // Front Windshield & Rear Glass
    const windshield = new THREE.Mesh(
      new THREE.PlaneGeometry(cabinW - 0.08, cabinH * 1.18),
      glassMat
    );
    windshield.position.set(0, groundOffset + bodyH + cabinH / 2, frontPillarZ - 0.13);
    windshield.rotation.x = -Math.PI / 2 + 1.18;
    chassisGroup.add(windshield);

    const rearGlass = new THREE.Mesh(
      new THREE.PlaneGeometry(cabinW - 0.08, cabinH * 1.1),
      glassMat
    );
    rearGlass.position.set(0, groundOffset + bodyH + cabinH / 2, rearPillarZ + 0.12);
    rearGlass.rotation.x = Math.PI / 2 - (isSuvOrHatch ? 1.35 : 1.05);
    chassisGroup.add(rearGlass);

    // Side Windows (partial, slightly open feel)
    for (const side of [-1, 1]) {
      const sideWin = new THREE.Mesh(
        new THREE.PlaneGeometry(cabinLen * 0.85, cabinH * 0.82),
        glassMat
      );
      sideWin.position.set(side * (cabinW / 2), groundOffset + bodyH + cabinH * 0.5, cabinZ);
      sideWin.rotation.y = (side * Math.PI) / 2;
      chassisGroup.add(sideWin);
    }

    // 3. Bumpers, Spoiler, Number Plates
    const frontBumperMat =
      custom.bumper === 'OffRoadBar'
        ? new THREE.MeshStandardMaterial({ color: 0x111111, metalness: 0.7, roughness: 0.4 })
        : darkTrimMat;
    const frontBumper = new THREE.Mesh(
      new THREE.BoxGeometry(lowerWidth * 0.98, bodyH * 0.35, 0.14),
      frontBumperMat
    );
    frontBumper.position.set(0, groundOffset + bodyH * 0.2, -halfL - 0.04);
    chassisGroup.add(frontBumper);

    const rearBumper = new THREE.Mesh(
      new THREE.BoxGeometry(lowerWidth * 0.98, bodyH * 0.35, 0.14),
      darkTrimMat
    );
    rearBumper.position.set(0, groundOffset + bodyH * 0.2, halfL + 0.04);
    chassisGroup.add(rearBumper);

    // Spoiler
    if (custom.spoiler !== 'None') {
      const spoilerY = groundOffset + bodyH + (custom.spoiler === 'GTWing' ? 0.24 : 0.06);
      const wing = new THREE.Mesh(
        new THREE.BoxGeometry(d.width * 0.92, 0.03, custom.spoiler === 'GTWing' ? 0.24 : 0.12),
        darkTrimMat
      );
      wing.position.set(0, spoilerY, halfL - 0.14);
      wing.castShadow = true;
      chassisGroup.add(wing);

      if (custom.spoiler === 'GTWing') {
        for (const sx of [-0.42, 0.42]) {
          const strut = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.22, 0.08), darkTrimMat);
          strut.position.set(sx, spoilerY - 0.11, halfL - 0.14);
          chassisGroup.add(strut);
        }
      }
    }

    // Number Plates
    const plateTex = ProceduralTextures.createNumberPlateTexture(custom.numberPlate);
    const plateMat = new THREE.MeshBasicMaterial({ map: plateTex });
    const frontPlate = new THREE.Mesh(new THREE.PlaneGeometry(0.46, 0.11), plateMat);
    frontPlate.position.set(0, groundOffset + bodyH * 0.25, -halfL - 0.115);
    frontPlate.rotation.y = Math.PI;
    chassisGroup.add(frontPlate);

    const rearPlate = new THREE.Mesh(new THREE.PlaneGeometry(0.46, 0.11), plateMat);
    rearPlate.position.set(0, groundOffset + bodyH * 0.28, halfL + 0.115);
    chassisGroup.add(rearPlate);

    // 4. Exterior Lights (Headlights, Taillights, Brake, Indicators, Reverse)
    const headlightColor =
      custom.headlightTint === 'HIDBlue'
        ? 0xa5d8ff
        : custom.headlightTint === 'YellowRally'
          ? 0xffd166
          : 0xfff8e7;
    const headlightMat = new THREE.MeshStandardMaterial({
      color: headlightColor,
      emissive: headlightColor,
      emissiveIntensity: 0.4,
    });
    const taillightColor = custom.taillightStyle === 'Smoked' ? 0x660708 : 0xd90429;
    const taillightMat = new THREE.MeshStandardMaterial({
      color: taillightColor,
      emissive: 0xd90429,
      emissiveIntensity: 0.2,
    });
    const brakeMat = new THREE.MeshStandardMaterial({
      color: 0xff0022,
      emissive: 0xff0022,
      emissiveIntensity: 0.1,
    });
    const indMat = new THREE.MeshStandardMaterial({
      color: 0xf59e0b,
      emissive: 0xf59e0b,
      emissiveIntensity: 0.0,
    });
    const revMat = new THREE.MeshStandardMaterial({
      color: 0xffffff,
      emissive: 0xffffff,
      emissiveIntensity: 0.0,
    });

    const headlightMeshes: THREE.Mesh[] = [];
    const headlightSpots: THREE.SpotLight[] = [];
    const taillightMeshes: THREE.Mesh[] = [];
    const brakeLightMeshes: THREE.Mesh[] = [];
    const leftIndicatorMeshes: THREE.Mesh[] = [];
    const rightIndicatorMeshes: THREE.Mesh[] = [];
    const reverseLightMeshes: THREE.Mesh[] = [];

    for (const side of [-1, 1]) {
      const hl = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.1, 0.05), headlightMat.clone());
      hl.position.set(side * (halfW - 0.24), groundOffset + bodyH * 0.62, -halfL - 0.01);
      chassisGroup.add(hl);
      headlightMeshes.push(hl);

      const spot = new THREE.SpotLight(headlightColor, 0, 55, Math.PI / 5, 0.45, 1.5);
      spot.position.set(side * (halfW - 0.24), groundOffset + bodyH * 0.62, -halfL - 0.1);
      const target = new THREE.Object3D();
      target.position.set(side * 0.6, groundOffset + 0.1, -halfL - 18);
      chassisGroup.add(target);
      spot.target = target;
      chassisGroup.add(spot);
      headlightSpots.push(spot);

      const tl = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.1, 0.05), taillightMat.clone());
      tl.position.set(side * (halfW - 0.24), groundOffset + bodyH * 0.68, halfL + 0.01);
      chassisGroup.add(tl);
      taillightMeshes.push(tl);

      const bl = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.08, 0.05), brakeMat.clone());
      bl.position.set(side * (halfW - 0.48), groundOffset + bodyH * 0.68, halfL + 0.012);
      chassisGroup.add(bl);
      brakeLightMeshes.push(bl);

      const indF = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.07, 0.05), indMat.clone());
      indF.position.set(side * (halfW - 0.1), groundOffset + bodyH * 0.55, -halfL - 0.01);
      chassisGroup.add(indF);

      const indR = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.07, 0.05), indMat.clone());
      indR.position.set(side * (halfW - 0.1), groundOffset + bodyH * 0.55, halfL + 0.01);
      chassisGroup.add(indR);

      if (side < 0) {
        leftIndicatorMeshes.push(indF, indR);
      } else {
        rightIndicatorMeshes.push(indF, indR);
      }

      const rev = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.06, 0.05), revMat.clone());
      rev.position.set(side * 0.3, groundOffset + bodyH * 0.52, halfL + 0.01);
      chassisGroup.add(rev);
      reverseLightMeshes.push(rev);
    }

    // 5. DETAILED 3D INTERIOR (High-Priority Requirement!)
    const driverX = -d.width * 0.23; // Left-hand or Right-hand? Standard LHD/RHD — let's use RHD (Indian style!) or LHD: let's put driver at +0.36 (Right-hand drive for Indian roads!) or -0.36. Actually RHD (+0.35) is super authentic for Indian roads! Let's use RHD (+0.35) or LHD (-0.35) — let's use RHD (+0.35) so Indian road driving feels awesome!
    const driverSideX = d.width * 0.22;
    const dashZ = frontPillarZ + 0.14;
    const dashY = groundOffset + bodyH + 0.08;

    // Dashboard Base Material
    const dashMat =
      custom.dashboardMaterial === 'CarbonFiber'
        ? new THREE.MeshStandardMaterial({
            map: ProceduralTextures.createCarbonFiberTexture(),
            roughness: 0.35,
            metalness: 0.3,
          })
        : custom.dashboardMaterial === 'WoodTrim'
          ? new THREE.MeshStandardMaterial({ color: 0x5c3a21, roughness: 0.3, metalness: 0.1 })
          : custom.dashboardMaterial === 'Alcantara'
            ? new THREE.MeshStandardMaterial({ color: 0x1e2024, roughness: 0.92 })
            : new THREE.MeshStandardMaterial({ color: 0x20242c, roughness: 0.6 });

    const dashMesh = new THREE.Mesh(
      new THREE.BoxGeometry(cabinW - 0.1, 0.24, 0.42),
      dashMat
    );
    dashMesh.position.set(0, dashY, dashZ);
    chassisGroup.add(dashMesh);

    // Interior Ambient Light Strip
    const ambientStripMat = new THREE.MeshBasicMaterial({
      color: new THREE.Color(custom.ambientLightColor),
    });
    const ambientStrip = new THREE.Mesh(
      new THREE.BoxGeometry(cabinW - 0.14, 0.014, 0.02),
      ambientStripMat
    );
    ambientStrip.position.set(0, dashY + 0.06, dashZ + 0.215);
    chassisGroup.add(ambientStrip);

    const interiorAmbientLight = new THREE.PointLight(
      new THREE.Color(custom.ambientLightColor),
      0.45,
      1.8
    );
    interiorAmbientLight.position.set(0, dashY + 0.22, cabinZ);
    chassisGroup.add(interiorAmbientLight);

    // Digital Instrument Cluster Screen
    const dashboardRenderer = new DashboardDisplayRenderer();
    const clusterMat = new THREE.MeshBasicMaterial({
      map: dashboardRenderer.clusterTexture,
    });
    const clusterScreen = new THREE.Mesh(new THREE.PlaneGeometry(0.36, 0.14), clusterMat);
    clusterScreen.position.set(driverSideX, dashY + 0.06, dashZ + 0.215);
    chassisGroup.add(clusterScreen);

    // Center Infotainment Screen
    const infoMat = new THREE.MeshBasicMaterial({
      map: dashboardRenderer.infoTexture,
    });
    const infoScreen = new THREE.Mesh(new THREE.PlaneGeometry(0.3, 0.17), infoMat);
    infoScreen.position.set(0, dashY + 0.08, dashZ + 0.22);
    infoScreen.rotation.y = driverSideX > 0 ? 0.12 : -0.12;
    chassisGroup.add(infoScreen);

    // Animated Steering Wheel
    const steeringWheel = new THREE.Group();
    steeringWheel.position.set(driverSideX, dashY + 0.09, dashZ + 0.34);
    steeringWheel.rotation.x = -0.28;

    const swColor =
      custom.steeringWheelStyle === 'LuxuryWood'
        ? 0x6b4423
        : custom.steeringWheelStyle === 'Racing'
          ? 0x111111
          : 0x1f242d;
    const swMat = new THREE.MeshStandardMaterial({ color: swColor, roughness: 0.45 });
    const swRim = new THREE.Mesh(
      new THREE.TorusGeometry(0.155, 0.02, 10, 28),
      swMat
    );
    steeringWheel.add(swRim);

    const swHub = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.055, 0.03, 16), darkTrimMat);
    swHub.rotation.x = Math.PI / 2;
    steeringWheel.add(swHub);

    // Spokes
    const spokeH = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.025, 0.02), darkTrimMat);
    steeringWheel.add(spokeH);
    const spokeV = new THREE.Mesh(new THREE.BoxGeometry(0.028, 0.14, 0.02), darkTrimMat);
    spokeV.position.set(0, -0.07, 0);
    steeringWheel.add(spokeV);

    // Top 12-o'clock marker
    const topMarker = new THREE.Mesh(
      new THREE.BoxGeometry(0.022, 0.045, 0.045),
      new THREE.MeshBasicMaterial({ color: 0xef4444 })
    );
    topMarker.position.set(0, 0.155, 0);
    steeringWheel.add(topMarker);
    chassisGroup.add(steeringWheel);

    // Pedals (Throttle, Brake, Clutch)
    const pedalMat = new THREE.MeshStandardMaterial({ color: 0x94a3b8, metalness: 0.7, roughness: 0.3 });
    const throttlePedal = new THREE.Mesh(new THREE.BoxGeometry(0.045, 0.11, 0.02), pedalMat);
    throttlePedal.position.set(driverSideX + 0.09, groundOffset + 0.14, dashZ + 0.12);
    throttlePedal.rotation.x = -0.35;
    chassisGroup.add(throttlePedal);

    const brakePedal = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.09, 0.02), pedalMat);
    brakePedal.position.set(driverSideX - 0.01, groundOffset + 0.16, dashZ + 0.12);
    brakePedal.rotation.x = -0.35;
    chassisGroup.add(brakePedal);

    const clutchPedal = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.09, 0.02), pedalMat);
    clutchPedal.position.set(driverSideX - 0.11, groundOffset + 0.16, dashZ + 0.12);
    clutchPedal.rotation.x = -0.35;
    chassisGroup.add(clutchPedal);

    // Center Console & Handbrake Lever
    const consoleMesh = new THREE.Mesh(
      new THREE.BoxGeometry(0.24, 0.18, cabinLen * 0.7),
      darkTrimMat
    );
    consoleMesh.position.set(0, groundOffset + 0.18, cabinZ);
    chassisGroup.add(consoleMesh);

    const handbrakeLever = new THREE.Group();
    handbrakeLever.position.set(0.06, groundOffset + 0.27, cabinZ + 0.12);
    const hbStick = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.03, 0.22), darkTrimMat);
    hbStick.position.set(0, 0, -0.09);
    handbrakeLever.add(hbStick);
    chassisGroup.add(handbrakeLever);

    // Gear Shifter
    const shifter = new THREE.Mesh(new THREE.CylinderGeometry(0.015, 0.015, 0.14, 8), pedalMat);
    shifter.position.set(0, groundOffset + 0.34, cabinZ - 0.12);
    chassisGroup.add(shifter);
    const shiftKnob = new THREE.Mesh(new THREE.SphereGeometry(0.028, 12, 12), darkTrimMat);
    shiftKnob.position.set(0, groundOffset + 0.42, cabinZ - 0.12);
    chassisGroup.add(shiftKnob);

    // Seats
    const seatMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(custom.seatColor),
      roughness: 0.75,
    });
    for (const sx of [-driverSideX, driverSideX]) {
      const cushion = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.1, 0.48), seatMat);
      cushion.position.set(sx, groundOffset + 0.2, cabinZ + 0.12);
      chassisGroup.add(cushion);

      const backrest = new THREE.Mesh(new THREE.BoxGeometry(0.44, 0.56, 0.1), seatMat);
      backrest.position.set(sx, groundOffset + 0.5, cabinZ + 0.34);
      backrest.rotation.x = 0.16;
      chassisGroup.add(backrest);

      const headrest = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.16, 0.09), seatMat);
      headrest.position.set(sx, groundOffset + 0.84, cabinZ + 0.38);
      chassisGroup.add(headrest);
    }

    // Windshield Wipers
    const wiperLeft = new THREE.Group();
    wiperLeft.position.set(-0.32, groundOffset + bodyH + 0.03, frontPillarZ - 0.22);
    const bladeL = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.015, 0.02), darkTrimMat);
    bladeL.position.set(0.22, 0, 0);
    wiperLeft.add(bladeL);
    chassisGroup.add(wiperLeft);

    const wiperRight = new THREE.Group();
    wiperRight.position.set(0.08, groundOffset + bodyH + 0.03, frontPillarZ - 0.22);
    const bladeR = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.015, 0.02), darkTrimMat);
    bladeR.position.set(0.22, 0, 0);
    wiperRight.add(bladeR);
    chassisGroup.add(wiperRight);

    // 6. Working Rear-View & Side Mirrors
    const mirrorFallbackMat = new THREE.MeshStandardMaterial({
      color: 0x334155,
      metalness: 0.95,
      roughness: 0.05,
    });

    const rearMirrorMesh = new THREE.Mesh(
      new THREE.PlaneGeometry(0.24, 0.075),
      rearMirrorTex
        ? new THREE.MeshBasicMaterial({ map: rearMirrorTex })
        : mirrorFallbackMat
    );
    rearMirrorMesh.position.set(0, roofY - 0.09, frontPillarZ - 0.02);
    // Flip horizontally so mirror reflects naturally
    rearMirrorMesh.scale.x = -1;
    chassisGroup.add(rearMirrorMesh);

    const leftMirrorMesh = new THREE.Mesh(
      new THREE.PlaneGeometry(0.16, 0.095),
      leftMirrorTex
        ? new THREE.MeshBasicMaterial({ map: leftMirrorTex })
        : mirrorFallbackMat
    );
    leftMirrorMesh.position.set(-halfW - 0.09, groundOffset + bodyH + 0.08, frontPillarZ + 0.04);
    leftMirrorMesh.rotation.y = 0.22;
    leftMirrorMesh.scale.x = -1;
    chassisGroup.add(leftMirrorMesh);

    const rightMirrorMesh = new THREE.Mesh(
      new THREE.PlaneGeometry(0.16, 0.095),
      rightMirrorTex
        ? new THREE.MeshBasicMaterial({ map: rightMirrorTex })
        : mirrorFallbackMat
    );
    rightMirrorMesh.position.set(halfW + 0.09, groundOffset + bodyH + 0.08, frontPillarZ + 0.04);
    rightMirrorMesh.rotation.y = -0.22;
    rightMirrorMesh.scale.x = -1;
    chassisGroup.add(rightMirrorMesh);

    // Mirror housings
    for (const side of [-1, 1]) {
      const housing = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.11, 0.06), paintMat);
      housing.position.set(side * (halfW + 0.09), groundOffset + bodyH + 0.08, frontPillarZ + 0.01);
      chassisGroup.add(housing);
    }

    // 7. 4 Animated Wheels
    const wheelPivots: THREE.Group[] = [];
    const wheelMeshes: THREE.Group[] = [];
    const halfTrack = d.trackWidth / 2;
    const halfBase = d.wheelbase / 2;
    const wheelPositions: [number, number, number][] = [
      [-halfTrack, d.wheelRadius, -halfBase], // FL
      [halfTrack, d.wheelRadius, -halfBase],  // FR
      [-halfTrack, d.wheelRadius, halfBase],  // RL
      [halfTrack, d.wheelRadius, halfBase],   // RR
    ];

    const tireMat = new THREE.MeshStandardMaterial({ color: 0x16181c, roughness: 0.85 });
    const rimMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(custom.alloyColor),
      metalness: 0.85,
      roughness: 0.2,
    });

    for (let i = 0; i < 4; i++) {
      const pivot = new THREE.Group();
      pivot.position.set(...wheelPositions[i]);
      root.add(pivot);
      wheelPivots.push(pivot);

      const wheelGroup = new THREE.Group();
      pivot.add(wheelGroup);
      wheelMeshes.push(wheelGroup);

      const tire = new THREE.Mesh(
        new THREE.CylinderGeometry(d.wheelRadius, d.wheelRadius, d.wheelWidth, 24),
        tireMat
      );
      tire.rotation.z = Math.PI / 2;
      tire.castShadow = true;
      wheelGroup.add(tire);

      const rimRadius = d.wheelRadius * 0.65;
      const rim = new THREE.Mesh(
        new THREE.CylinderGeometry(rimRadius, rimRadius, d.wheelWidth + 0.01, 16),
        rimMat
      );
      rim.rotation.z = Math.PI / 2;
      wheelGroup.add(rim);

      // Spokes for visual spin feedback
      const spokeCount = custom.alloyStyle === 'Sport5' ? 5 : custom.alloyStyle === 'Mesh' ? 8 : 6;
      for (let s = 0; s < spokeCount; s++) {
        const spoke = new THREE.Mesh(
          new THREE.BoxGeometry(d.wheelWidth + 0.02, rimRadius * 1.85, 0.028),
          rimMat
        );
        spoke.rotation.x = (s / spokeCount) * Math.PI;
        wheelGroup.add(spoke);
      }
    }

    const driverHeadPos = new THREE.Vector3(
      driverSideX,
      groundOffset + bodyH + cabinH * 0.62,
      cabinZ + 0.14
    );
    const dashCamPos = new THREE.Vector3(driverSideX, dashY + 0.26, dashZ + 0.08);
    const bonnetCamPos = new THREE.Vector3(0, groundOffset + bodyH + 0.25, -halfL * 0.45);

    const dispose = () => {
      dashboardRenderer.dispose();
      root.traverse((obj) => {
        if (obj instanceof THREE.Mesh) {
          obj.geometry.dispose();
          if (Array.isArray(obj.material)) {
            obj.material.forEach((m) => m.dispose());
          } else {
            obj.material.dispose();
          }
        }
      });
    };

    return {
      root,
      chassisGroup,
      wheelPivots,
      wheelMeshes,
      steeringWheel,
      throttlePedal,
      brakePedal,
      clutchPedal,
      handbrakeLever,
      wiperLeft,
      wiperRight,
      headlightSpots,
      headlightMeshes,
      taillightMeshes,
      brakeLightMeshes,
      leftIndicatorMeshes,
      rightIndicatorMeshes,
      reverseLightMeshes,
      rearMirrorMesh,
      leftMirrorMesh,
      rightMirrorMesh,
      dashboardRenderer,
      interiorAmbientLight,
      driverHeadPos,
      dashCamPos,
      bonnetCamPos,
      dispose,
    };
  }

  public static syncVisuals(
    built: BuiltVehicle,
    state: VehiclePhysicsState,
    spec: VehicleSpec,
    custom: VehicleCustomization,
    timeOfDay: number,
    dt: number,
    elapsedTime: number
  ): void {
    // Root transform
    built.root.position.set(state.position.x, state.position.y, state.position.z);
    built.root.rotation.y = state.heading;

    // Chassis pitch, roll & ride height
    built.chassisGroup.rotation.x = state.pitch;
    built.chassisGroup.rotation.z = state.roll;
    const avgComp =
      (state.suspensionCompression[0] +
        state.suspensionCompression[1] +
        state.suspensionCompression[2] +
        state.suspensionCompression[3]) /
      4;
    built.chassisGroup.position.y = -(avgComp - 0.35) * spec.suspensionTravel;

    // Wheels: steering & spin
    const spinDelta = (state.speedMs / spec.dimensions.wheelRadius) * dt;
    // Determine forward/reverse sign
    const sinH = Math.sin(state.heading);
    const cosH = Math.cos(state.heading);
    const vFwd = state.velocity.x * -sinH + state.velocity.z * -cosH;
    const spinDir = vFwd >= 0 ? -1 : 1;

    for (let i = 0; i < 4; i++) {
      if (i < 2) {
        built.wheelPivots[i].rotation.y = state.steeringAngle;
      }
      built.wheelMeshes[i].rotation.x += spinDelta * spinDir;
    }

    // Interior animations
    built.steeringWheel.rotation.z = state.steeringAngle * 2.4;
    built.throttlePedal.rotation.x = -0.35 - state.throttle * 0.25;
    built.brakePedal.rotation.x = -0.35 - state.brake * 0.22;
    built.clutchPedal.rotation.x = -0.35 - state.clutch * 0.22;
    built.handbrakeLever.rotation.x = state.handbrake ? 0.45 : 0;

    // Wipers
    if (state.wipersOn) {
      const sweep = Math.abs(Math.sin(elapsedTime * 3.8)) * 1.15;
      built.wiperLeft.rotation.z = sweep;
      built.wiperRight.rotation.z = sweep;
    } else {
      built.wiperLeft.rotation.z = 0;
      built.wiperRight.rotation.z = 0;
    }

    // Exterior Lights
    const spotIntensity = state.headlightsOn ? (state.highBeamsOn ? 9.5 : 5.2) : 0;
    for (const spot of built.headlightSpots) {
      spot.intensity = spotIntensity;
    }
    for (const m of built.headlightMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity = state.headlightsOn
        ? state.highBeamsOn
          ? 2.2
          : 1.2
        : 0.2;
    }
    for (const m of built.taillightMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity = state.headlightsOn ? 1.2 : 0.2;
    }
    for (const m of built.brakeLightMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity =
        state.brake > 0.05 || state.handbrake ? 2.4 : 0.1;
    }
    for (const m of built.reverseLightMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity = state.gear === -1 ? 2.0 : 0.0;
    }

    const blinkOn = Math.floor(elapsedTime * 2.4) % 2 === 0;
    const leftOn = (state.leftIndicator || state.hazardLights) && blinkOn;
    const rightOn = (state.rightIndicator || state.hazardLights) && blinkOn;
    for (const m of built.leftIndicatorMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity = leftOn ? 2.2 : 0.0;
    }
    for (const m of built.rightIndicatorMeshes) {
      (m.material as THREE.MeshStandardMaterial).emissiveIntensity = rightOn ? 2.2 : 0.0;
    }

    // Dashboard & Infotainment live update
    built.dashboardRenderer.update(
      state,
      spec,
      custom.ambientLightColor,
      timeOfDay,
      blinkOn
    );
  }
}
