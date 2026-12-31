import type { CameraMode } from "../types";
import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";

// Auditorium interior bounds (Three.js Y-up, screen at Z = -8.9, back wall at Z = +8.5)
const BOUNDS = {
  minX: -6.4,
  maxX: 6.4,
  minY: 1.0,
  maxY: 6.6,
  minZ: -7.8,
  maxZ: 7.9,
};

const SCREEN_CENTER = new THREE.Vector3(0, 3.35, -8.9);

const PRESETS: Record<
  Exclude<CameraMode, "seat" | "screen_view">,
  { pos: THREE.Vector3; target: THREE.Vector3 }
> = {
  overview: {
    pos: new THREE.Vector3(4.9, 4.45, 7.0),
    target: new THREE.Vector3(-0.3, 2.15, -3.6),
  },
  front: {
    pos: new THREE.Vector3(0.0, 3.35, 6.8),
    target: new THREE.Vector3(0.0, 2.65, -8.5),
  },
  free: {
    pos: new THREE.Vector3(-3.8, 3.2, 4.8),
    target: new THREE.Vector3(0.4, 2.5, -6.5),
  },
};

export class CameraController {
  readonly camera: THREE.PerspectiveCamera;
  readonly controls: OrbitControls;
  private mode: CameraMode = "overview";
  private transitioning = false;
  private goalPos = new THREE.Vector3();
  private goalTarget = new THREE.Vector3();
  private onModeChange?: (mode: CameraMode) => void;

  constructor(
    camera: THREE.PerspectiveCamera,
    domElement: HTMLElement,
    onModeChange?: (mode: CameraMode) => void,
  ) {
    this.camera = camera;
    this.onModeChange = onModeChange;
    this.controls = new OrbitControls(camera, domElement);
    this.controls.enableDamping = true;
    this.controls.dampingFactor = 0.065;
    this.controls.enablePan = true;
    this.controls.maxDistance = 16.5;
    this.controls.minDistance = 1.6;
    this.controls.maxPolarAngle = Math.PI * 0.56;
    this.controls.minPolarAngle = Math.PI * 0.14;
    this.controls.rotateSpeed = 0.58;
    this.controls.zoomSpeed = 0.72;
    this.controls.panSpeed = 0.55;

    // Cancel auto-transition when user interacts directly
    this.controls.addEventListener("start", () => {
      this.transitioning = false;
    });

    // Apply initial hero overview instantaneously
    this.camera.position.copy(PRESETS.overview.pos);
    this.controls.target.copy(PRESETS.overview.target);
    this.controls.update();
  }

  get currentMode(): CameraMode {
    return this.mode;
  }

  setMode(mode: CameraMode, seatWorldPos?: THREE.Vector3): void {
    this.mode = mode;
    if (mode === "seat" && seatWorldPos) {
      this.goalTarget.set(seatWorldPos.x, seatWorldPos.y + 0.65, seatWorldPos.z);
      const offsetX = seatWorldPos.x >= 0 ? -1.45 : 1.45;
      this.goalPos.set(
        THREE.MathUtils.clamp(seatWorldPos.x + offsetX, BOUNDS.minX, BOUNDS.maxX),
        THREE.MathUtils.clamp(seatWorldPos.y + 1.55, BOUNDS.minY, BOUNDS.maxY),
        THREE.MathUtils.clamp(seatWorldPos.z + 2.35, BOUNDS.minZ, BOUNDS.maxZ),
      );
      this.transitioning = true;
    } else if (mode === "screen_view" && seatWorldPos) {
      // Simulated eye-level perspective from the selected seat toward the screen
      this.goalPos.set(
        THREE.MathUtils.clamp(seatWorldPos.x, BOUNDS.minX, BOUNDS.maxX),
        THREE.MathUtils.clamp(seatWorldPos.y + 1.16, BOUNDS.minY, BOUNDS.maxY),
        THREE.MathUtils.clamp(seatWorldPos.z - 0.08, BOUNDS.minZ, BOUNDS.maxZ),
      );
      this.goalTarget.copy(SCREEN_CENTER);
      this.transitioning = true;
    } else {
      const preset = PRESETS[mode === "seat" || mode === "screen_view" ? "overview" : mode];
      this.goalPos.copy(preset.pos);
      this.goalTarget.copy(preset.target);
      this.transitioning = true;
    }
    this.onModeChange?.(mode);
  }

  focusOnSeat(seatWorldPos: THREE.Vector3, lookAtScreen = false): void {
    this.setMode(lookAtScreen ? "screen_view" : "seat", seatWorldPos);
  }

  update(delta: number): void {
    const t = 1 - Math.exp(-5.0 * delta);
    if (this.transitioning) {
      this.camera.position.lerp(this.goalPos, t);
      this.controls.target.lerp(this.goalTarget, t);
      if (
        this.camera.position.distanceTo(this.goalPos) < 0.04 &&
        this.controls.target.distanceTo(this.goalTarget) < 0.04
      ) {
        this.transitioning = false;
      }
    }

    this.controls.update();

    // Clamp camera strictly inside the auditorium walls
    this.camera.position.x = THREE.MathUtils.clamp(this.camera.position.x, BOUNDS.minX, BOUNDS.maxX);
    this.camera.position.y = THREE.MathUtils.clamp(this.camera.position.y, BOUNDS.minY, BOUNDS.maxY);
    this.camera.position.z = THREE.MathUtils.clamp(this.camera.position.z, BOUNDS.minZ, BOUNDS.maxZ);
  }

  dispose(): void {
    this.controls.dispose();
  }
}
