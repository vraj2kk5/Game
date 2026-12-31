import { ControlSettings } from '@/types/game';
import { PhysicsInput } from '@/physics/VehiclePhysics';

export interface ActionCallbacks {
  onCameraNext?: () => void;
  onCameraPrev?: () => void;
  onToggleHeadlights?: () => void;
  onToggleHighBeams?: () => void;
  onToggleWipers?: () => void;
  onToggleLeftIndicator?: () => void;
  onToggleRightIndicator?: () => void;
  onToggleHazard?: () => void;
  onToggleCruiseControl?: () => void;
  onTogglePause?: () => void;
  onToggleMap?: () => void;
  onInteract?: () => void;
  onResetVehicle?: () => void;
  onToggleHud?: () => void;
}

export class InputManager {
  private keys = new Set<string>();
  private justPressed = new Set<string>();
  private smoothSteer = 0;
  private smoothThrottle = 0;
  private smoothBrake = 0;

  public mouseLookDeltaX = 0;
  public mouseLookDeltaY = 0;
  public mouseWheelDelta = 0;
  private isDraggingMouse = false;
  private lastMouseX = 0;
  private lastMouseY = 0;

  private callbacks: ActionCallbacks = {};
  private prevGamepadButtons: boolean[] = [];

  constructor(private targetElement: HTMLElement | Window = window) {
    window.addEventListener('keydown', this.handleKeyDown);
    window.addEventListener('keyup', this.handleKeyUp);
    window.addEventListener('blur', this.handleBlur);
    if (this.targetElement instanceof HTMLElement) {
      this.targetElement.addEventListener('mousedown', this.handleMouseDown);
      window.addEventListener('mousemove', this.handleMouseMove);
      window.addEventListener('mouseup', this.handleMouseUp);
      this.targetElement.addEventListener('wheel', this.handleWheel, { passive: true });
    }
  }

  public setCallbacks(cb: ActionCallbacks): void {
    this.callbacks = cb;
  }

  private handleBlur = (): void => {
    this.keys.clear();
    this.justPressed.clear();
    this.isDraggingMouse = false;
  };

  private handleKeyDown = (e: KeyboardEvent): void => {
    if (
      e.target instanceof HTMLInputElement ||
      e.target instanceof HTMLTextAreaElement ||
      e.target instanceof HTMLSelectElement
    ) {
      return;
    }

    const code = e.code;
    if (!this.keys.has(code)) {
      this.justPressed.add(code);
      this.dispatchKeyAction(code);
    }
    this.keys.add(code);
  };

  private handleKeyUp = (e: KeyboardEvent): void => {
    this.keys.delete(e.code);
  };

  private handleMouseDown = (e: MouseEvent): void => {
    if (e.button === 0 || e.button === 2) {
      this.isDraggingMouse = true;
      this.lastMouseX = e.clientX;
      this.lastMouseY = e.clientY;
    }
  };

  private handleMouseMove = (e: MouseEvent): void => {
    if (!this.isDraggingMouse) return;
    const dx = e.clientX - this.lastMouseX;
    const dy = e.clientY - this.lastMouseY;
    this.lastMouseX = e.clientX;
    this.lastMouseY = e.clientY;
    this.mouseLookDeltaX += dx;
    this.mouseLookDeltaY += dy;
  };

  private handleMouseUp = (): void => {
    this.isDraggingMouse = false;
  };

  private handleWheel = (e: WheelEvent): void => {
    this.mouseWheelDelta += e.deltaY;
  };

  private dispatchKeyAction(code: string): void {
    switch (code) {
      case 'KeyC':
        this.callbacks.onCameraNext?.();
        break;
      case 'KeyV':
        this.callbacks.onCameraPrev?.();
        break;
      case 'KeyL':
        this.callbacks.onToggleHeadlights?.();
        break;
      case 'KeyK':
        this.callbacks.onToggleHighBeams?.();
        break;
      case 'KeyP':
        this.callbacks.onToggleWipers?.();
        break;
      case 'BracketLeft':
      case 'KeyQ':
        this.callbacks.onToggleLeftIndicator?.();
        break;
      case 'BracketRight':
      case 'KeyE':
        this.callbacks.onToggleRightIndicator?.();
        break;
      case 'KeyX':
        this.callbacks.onToggleHazard?.();
        break;
      case 'KeyU':
        this.callbacks.onToggleCruiseControl?.();
        break;
      case 'Escape':
        this.callbacks.onTogglePause?.();
        break;
      case 'KeyM':
        this.callbacks.onToggleMap?.();
        break;
      case 'KeyF':
        this.callbacks.onInteract?.();
        break;
      case 'KeyR':
        this.callbacks.onResetVehicle?.();
        break;
      case 'KeyH':
        this.callbacks.onToggleHud?.();
        break;
    }
  }

  public isHornPressed(): boolean {
    return this.keys.has('KeyG') || this.keys.has('KeyB');
  }

  public consumeMouseLook(): { dx: number; dy: number; wheel: number } {
    const res = {
      dx: this.mouseLookDeltaX,
      dy: this.mouseLookDeltaY,
      wheel: this.mouseWheelDelta,
    };
    this.mouseLookDeltaX = 0;
    this.mouseLookDeltaY = 0;
    this.mouseWheelDelta = 0;
    return res;
  }

  public pollPhysicsInput(dt: number, settings: ControlSettings): PhysicsInput {
    // Keyboard inputs
    let kbThrottle =
      this.keys.has('KeyW') || this.keys.has('ArrowUp') ? 1 : 0;
    let kbBrake =
      this.keys.has('KeyS') || this.keys.has('ArrowDown') ? 1 : 0;
    let kbSteer = 0;
    if (this.keys.has('KeyA') || this.keys.has('ArrowLeft')) kbSteer += 1;
    if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) kbSteer -= 1;

    const kbHandbrake = this.keys.has('Space');
    const kbClutch = this.keys.has('ShiftLeft') || this.keys.has('ShiftRight') ? 1 : 0;

    let shiftUp = this.justPressed.has('KeyE') ? false : this.justPressed.has('Period') || this.justPressed.has('NumpadAdd') || this.justPressed.has('Equal');
    let shiftDown = this.justPressed.has('Comma') || this.justPressed.has('NumpadSubtract') || this.justPressed.has('Minus');
    // Also support Shift/Ctrl or Arrow-free keys: PageUp/PageDown or Z/X? Let's use PageUp / RShift? Actually let's use KeyT/KeyY or Up/Down? Let's support ShiftUp = 'KeyN' / 'Period' / 'Equal' and ShiftDown = 'KeyZ' / 'Comma' / 'Minus'
    if (this.justPressed.has('KeyN')) shiftUp = true;
    if (this.justPressed.has('KeyZ')) shiftDown = true;

    let toggleEngine = this.justPressed.has('KeyI');

    // Gamepad / Steering Wheel support (Xbox, PlayStation, Racing Wheels)
    let gpThrottle = 0;
    let gpBrake = 0;
    let gpSteer = 0;
    let gpHandbrake = false;
    let gpClutch = 0;

    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    const pad = pads[0] || pads[1] || pads[2] || pads[3];
    if (pad) {
      const dz = settings.gamepadDeadzone;
      const rawSteer = -(pad.axes[0] ?? 0);
      if (Math.abs(rawSteer) > dz) {
        const norm = (Math.abs(rawSteer) - dz) / (1 - dz);
        gpSteer =
          Math.sign(rawSteer) *
          Math.pow(norm, settings.steeringLinearity) *
          settings.steeringSensitivity;
      }

      // Standard Xbox/PS triggers: button 7 = RT (throttle), button 6 = LT (brake)
      const rt = pad.buttons[7]?.value ?? 0;
      const lt = pad.buttons[6]?.value ?? 0;
      gpThrottle = rt > 0.03 ? rt : 0;
      gpBrake = lt > 0.03 ? lt : 0;

      // Wheel pedals fallback (axes 2 / 3)
      if (gpThrottle === 0 && pad.axes.length > 3 && pad.axes[3] < -0.1) {
        gpThrottle = Math.min(1, -pad.axes[3]);
      }

      gpHandbrake = pad.buttons[0]?.pressed || pad.buttons[2]?.pressed || false; // A/Cross or X/Square
      gpClutch = pad.buttons[4]?.pressed ? 1 : 0; // LB / L1

      // Edge-triggered gamepad buttons
      const b5 = pad.buttons[5]?.pressed ?? false; // RB: Shift Up
      const b4 = pad.buttons[4]?.pressed ?? false; // LB: Shift Down (when not holding clutch)
      const b3 = pad.buttons[3]?.pressed ?? false; // Y/Triangle: Camera
      const b1 = pad.buttons[1]?.pressed ?? false; // B/Circle: Horn or Engine

      if (b5 && !this.prevGamepadButtons[5]) shiftUp = true;
      if (b4 && !this.prevGamepadButtons[4] && settings.transmission === 'Manual') shiftDown = true;
      if (b3 && !this.prevGamepadButtons[3]) this.callbacks.onCameraNext?.();
      if (b1 && !this.prevGamepadButtons[1]) toggleEngine = true;

      this.prevGamepadButtons = pad.buttons.map((b) => b.pressed);
    }

    // Smooth keyboard inputs for natural driving feel
    const steerSpeed = 5.5 * settings.steeringSensitivity;
    const targetSteer = Math.max(-1, Math.min(1, kbSteer + gpSteer));
    this.smoothSteer += (targetSteer - this.smoothSteer) * Math.min(1, steerSpeed * dt);

    const targetThrottle = Math.max(kbThrottle, gpThrottle);
    const targetBrake = Math.max(kbBrake, gpBrake);
    this.smoothThrottle += (targetThrottle - this.smoothThrottle) * Math.min(1, 10 * dt);
    this.smoothBrake += (targetBrake - this.smoothBrake) * Math.min(1, 12 * dt);

    this.justPressed.clear();

    return {
      throttle: this.smoothThrottle,
      brake: this.smoothBrake,
      steer: this.smoothSteer,
      clutch: Math.max(kbClutch, gpClutch),
      handbrake: kbHandbrake || gpHandbrake,
      shiftUp,
      shiftDown,
      toggleEngine,
    };
  }

  public triggerVibration(intensity: number, durationMs: number, enabled: boolean): void {
    if (!enabled || intensity <= 0.05) return;
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    const pad = pads[0];
    if (pad && 'vibrationActuator' in pad && pad.vibrationActuator) {
      try {
        (pad.vibrationActuator as GamepadHapticActuator).playEffect('dual-rumble', {
          startDelay: 0,
          duration: durationMs,
          weakMagnitude: Math.min(1, intensity),
          strongMagnitude: Math.min(1, intensity * 0.7),
        });
      } catch {
        // Ignore unsupported haptic calls
      }
    }
  }

  public dispose(): void {
    window.removeEventListener('keydown', this.handleKeyDown);
    window.removeEventListener('keyup', this.handleKeyUp);
    window.removeEventListener('blur', this.handleBlur);
    window.removeEventListener('mousemove', this.handleMouseMove);
    window.removeEventListener('mouseup', this.handleMouseUp);
  }
}
