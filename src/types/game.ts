export type VehicleCategory =
  | 'Hatchback'
  | 'Sedan'
  | 'SUV'
  | 'Luxury'
  | 'Sports'
  | 'Supercar'
  | 'Electric'
  | 'Off-Road';

export type FuelType = 'Petrol' | 'Diesel' | 'CNG' | 'Electric' | 'Hybrid';

export type DrivetrainType = 'FWD' | 'RWD' | 'AWD' | '4WD';

export type TransmissionType = 'Automatic' | 'Manual';

export type DrivingMode = 'Arcade' | 'Simulation' | 'Hardcore';

export type CameraMode =
  | 'FirstPerson'
  | 'Dashboard'
  | 'Bonnet'
  | 'ThirdPerson'
  | 'Cinematic'
  | 'Free'
  | 'RearView';

export type WeatherType =
  | 'Clear'
  | 'Cloudy'
  | 'Rain'
  | 'HeavyRain'
  | 'Thunderstorm'
  | 'Fog';

export type TimePreset = 'Sunrise' | 'Day' | 'Sunset' | 'Night';

export type GraphicsPreset =
  | 'VeryLow'
  | 'Low'
  | 'Medium'
  | 'High'
  | 'Ultra'
  | 'Custom';

export type GameModeType =
  | 'FreeRoam'
  | 'Realistic'
  | 'Highway'
  | 'OffRoad'
  | 'TestDrive'
  | 'Racing'
  | 'Parking'
  | 'Sandbox';

export type SurfaceType =
  | 'Asphalt'
  | 'WetAsphalt'
  | 'Concrete'
  | 'Dirt'
  | 'Gravel'
  | 'Grass'
  | 'Sand'
  | 'Mud';

export type BiomeType =
  | 'City'
  | 'Residential'
  | 'IndianRoad'
  | 'Highway'
  | 'Village'
  | 'Mountain'
  | 'Forest'
  | 'Coastal'
  | 'Industrial';

export type EngineSoundProfile =
  | 'Inline3_Economy'
  | 'Inline4_Turbo'
  | 'Inline4_Diesel'
  | 'V6_Luxury'
  | 'V8_Muscle'
  | 'Flat6_Sports'
  | 'V10_Supercar'
  | 'V12_Hypercar'
  | 'Electric_Whine';

export interface VehicleDimensions {
  length: number;
  width: number;
  height: number;
  wheelbase: number;
  trackWidth: number;
  wheelRadius: number;
  wheelWidth: number;
  groundClearance: number;
}

export interface VehicleSpec {
  id: string;
  name: string;
  brand: string;
  inspiredBy: string;
  category: VehicleCategory;
  fuelType: FuelType;
  drivetrain: DrivetrainType;
  engineDescription: string;
  horsepower: number;
  torqueNm: number;
  massKg: number;
  gearRatios: number[];
  finalDrive: number;
  maxRpm: number;
  idleRpm: number;
  redlineRpm: number;
  topSpeedKmh: number;
  accel0To100Sec: number;
  brakingPower: number;
  fuelCapacityLiters: number;
  batteryCapacityKwh: number;
  suspensionStiffness: number;
  suspensionDamping: number;
  suspensionTravel: number;
  steeringMaxAngleDeg: number;
  gripFactor: number;
  dragCoefficient: number;
  soundProfile: EngineSoundProfile;
  defaultColor: string;
  dimensions: VehicleDimensions;
  hasTurbo: boolean;
  isOpenWheel?: boolean;
}

export interface VehicleCustomization {
  bodyColor: string;
  finish: 'Gloss' | 'Metallic' | 'Matte';
  alloyStyle: 'Standard' | 'Sport5' | 'Mesh' | 'Aero' | 'OffRoadBeadlock';
  alloyColor: string;
  tireType: 'AllSeason' | 'Sport' | 'SemiSlick' | 'OffRoad';
  windowTint: number; // 0 to 0.85
  spoiler: 'None' | 'Lip' | 'GTWing' | 'Ducktail';
  bumper: 'Stock' | 'Sport' | 'OffRoadBar';
  bodyKit: 'Stock' | 'Street' | 'Widebody';
  headlightTint: 'White' | 'HIDBlue' | 'YellowRally';
  taillightStyle: 'Red' | 'Smoked' | 'Sequential';
  numberPlate: string;
  decal: 'None' | 'RacingStripes' | 'SideStripe' | 'NumberRoundel';
  rideHeightOffset: number; // -0.06 to +0.10 meters
  // Interior customization
  seatColor: string;
  dashboardMaterial: 'SoftTouch' | 'CarbonFiber' | 'WoodTrim' | 'Alcantara';
  steeringWheelStyle: 'Standard' | 'SportFlatBottom' | 'Racing' | 'LuxuryWood';
  ambientLightColor: string;
  interiorTrimColor: string;
}

export interface VehicleUpgrades {
  ecuStage: 0 | 1 | 2 | 3; // 0 = stock
  forcedInduction: 'None' | 'Turbo' | 'TwinTurbo' | 'Supercharger';
  transmissionLevel: 0 | 1 | 2;
  brakeLevel: 0 | 1 | 2;
  suspensionLevel: 0 | 1 | 2;
  tireLevel: 0 | 1 | 2;
  exhaustLevel: 0 | 1 | 2;
  weightReductionLevel: 0 | 1 | 2;
}

export interface VehiclePhysicsState {
  position: { x: number; y: number; z: number };
  velocity: { x: number; y: number; z: number };
  heading: number; // radians
  pitch: number;
  roll: number;
  speedMs: number;
  speedKmh: number;
  rpm: number;
  gear: number; // -1 = R, 0 = N, 1..N = forward
  clutch: number; // 0..1
  throttle: number; // 0..1
  brake: number; // 0..1
  handbrake: boolean;
  steeringAngle: number; // radians
  steeringInput: number; // -1..1
  engineRunning: boolean;
  engineTempC: number;
  fuelOrBatteryPct: number; // 0..100
  odometerKm: number;
  tripKm: number;
  tireWearPct: number; // 0..100 (100 = fresh)
  damagePct: number; // 0..100 (0 = pristine)
  dirtPct: number; // 0..100
  absActive: boolean;
  tcsActive: boolean;
  escActive: boolean;
  wheelSlip: number; // 0..1
  surface: SurfaceType;
  biome: BiomeType;
  grounded: boolean;
  suspensionCompression: [number, number, number, number]; // FL, FR, RL, RR
  headlightsOn: boolean;
  highBeamsOn: boolean;
  leftIndicator: boolean;
  rightIndicator: boolean;
  hazardLights: boolean;
  wipersOn: boolean;
  hornActive: boolean;
  cruiseControlSpeedKmh: number | null;
}

export interface GraphicsSettings {
  preset: GraphicsPreset;
  renderScale: number; // 0.5 to 1.25
  shadowsEnabled: boolean;
  shadowMapSize: 512 | 1024 | 2048;
  drawDistance: number; // 180 to 600
  trafficDensity: number; // 0 to 1
  mirrorQuality: 'Off' | 'Low' | 'Medium' | 'High';
  antialiasing: boolean;
  particlesEnabled: boolean;
  targetFps: 30 | 60;
}

export interface ControlSettings {
  steeringSensitivity: number; // 0.4 to 2.0
  steeringLinearity: number; // 0.5 to 2.0
  gamepadDeadzone: number; // 0.02 to 0.35
  vibrationEnabled: boolean;
  invertYCamera: boolean;
  transmission: TransmissionType;
  drivingMode: DrivingMode;
  absEnabled: boolean;
  tcsEnabled: boolean;
  escEnabled: boolean;
}

export interface OwnershipSettings {
  realisticFuelConsumption: boolean;
  realisticDamage: boolean;
  tireWearEnabled: boolean;
  trafficEnabled: boolean;
  trafficRulesStrict: boolean;
}

export interface AudioSettings {
  masterVolume: number; // 0..1
  engineVolume: number;
  environmentVolume: number;
  effectsVolume: number;
  muted: boolean;
}

export interface GameSettings {
  graphics: GraphicsSettings;
  controls: ControlSettings;
  ownership: OwnershipSettings;
  audio: AudioSettings;
  hudMode: 'Detailed' | 'Minimal';
  units: 'KMH' | 'MPH';
}

export interface Landmark {
  id: string;
  name: string;
  type:
    | 'CityCenter'
    | 'PetrolPump'
    | 'EVCharger'
    | 'Dealership'
    | 'Garage'
    | 'TollPlaza'
    | 'ParkingZone'
    | 'RaceStart'
    | 'OffRoadTrail'
    | 'CoastalView'
    | 'MountainPeak'
    | 'Village'
    | 'Industrial';
  x: number;
  z: number;
  biome: BiomeType;
  description: string;
}

export interface SaveData {
  version: number;
  timestamp: number;
  selectedVehicleId: string;
  playerPosition: { x: number; y: number; z: number; heading: number };
  gameMode: GameModeType;
  weather: WeatherType;
  timeOfDay: number; // 0..24 hours
  customizations: Record<string, VehicleCustomization>;
  upgrades: Record<string, VehicleUpgrades>;
  vehicleStates: Record<
    string,
    {
      odometerKm: number;
      tripKm: number;
      fuelOrBatteryPct: number;
      tireWearPct: number;
      damagePct: number;
      dirtPct: number;
    }
  >;
  stats: {
    totalDistanceKm: number;
    topSpeedReachedKmh: number;
    totalDriveTimeSec: number;
    racesCompleted: number;
    parkingChallengesCompleted: number;
  };
  settings: GameSettings;
}
