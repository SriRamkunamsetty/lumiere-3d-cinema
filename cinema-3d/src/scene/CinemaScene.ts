import { FlutterBridge } from "../bridge/FlutterBridge";
import { CameraController } from "../camera/CameraController";
import { QualityManager } from "../performance/QualityManager";
import { SeatManager, type ManagedSeat } from "../seats/SeatManager";
import { TrailerPlayer } from "../trailer/TrailerPlayer";
import type {
  CameraMode,
  FlutterIncomingMessage,
  GraphicsQuality,
  LoadCinemaPayload,
  SeatRecord,
} from "../types";
import * as THREE from "three";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";

export interface SceneCallbacks {
  onReady?: (seatCount: number, hallName: string) => void;
  onProgress?: (ratio: number) => void;
  onSelectionChange?: (seats: ManagedSeat[]) => void;
  onTrailerState?: (
    playing: boolean,
    muted: boolean,
    error: string | null,
    title: string,
    currentTime: number,
    duration: number,
  ) => void;
  onCameraMode?: (mode: CameraMode) => void;
  onNotice?: (message: string) => void;
  onFps?: (fps: number) => void;
}

export class CinemaScene {
  private container: HTMLElement;
  private renderer: THREE.WebGLRenderer;
  private scene: THREE.Scene;
  private camera: THREE.PerspectiveCamera;
  private cameraCtrl: CameraController;
  private quality = new QualityManager();
  private seats = new SeatManager();
  private bridge = new FlutterBridge();
  private trailer: TrailerPlayer;
  private screenBounceLight: THREE.PointLight;
  private raycaster = new THREE.Raycaster();
  private pointer = new THREE.Vector2();
  private clock = new THREE.Clock();
  private rafId = 0;
  private pointerDownPos = { x: 0, y: 0 };
  private disposed = false;
  private currentModel: THREE.Object3D | null = null;
  private hallName = "Audi 1 — Grand Premiere";
  private callbacks: SceneCallbacks;
  private lastInspectedSeat: ManagedSeat | null = null;
  private fpsFrames = 0;
  private fpsLastTime = performance.now();

  constructor(container: HTMLElement, callbacks: SceneCallbacks = {}) {
    this.container = container;
    this.callbacks = callbacks;

    this.renderer = new THREE.WebGLRenderer({
      antialias: true,
      powerPreference: "high-performance",
      alpha: false,
    });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.18;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.setSize(container.clientWidth, container.clientHeight);
    this.quality.apply(this.quality.quality, this.renderer);
    container.appendChild(this.renderer.domElement);

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x09080c);
    this.scene.fog = new THREE.FogExp2(0x09080c, 0.018);

    // Subtle procedural HDR environment for realistic brass & anodized metal reflections
    const pmrem = new THREE.PMREMGenerator(this.renderer);
    const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    this.scene.environment = envTex;
    this.scene.environmentIntensity = 0.28;
    pmrem.dispose();

    const aspect = Math.max(1, container.clientWidth) / Math.max(1, container.clientHeight);
    // Wider dynamic vertical FOV on portrait phones so ALL rows + full screen fit effortlessly!
    const adaptiveFov = aspect < 0.85 ? 74 : aspect < 1.1 ? 60 : 48;
    this.camera = new THREE.PerspectiveCamera(adaptiveFov, aspect, 0.1, 80);

    this.cameraCtrl = new CameraController(this.camera, this.renderer.domElement, (mode) => {
      this.callbacks.onCameraMode?.(mode);
      this.bridge.emit({ event: "onCameraModeChanged", data: { mode } });
    });

    // Dynamic screen bounce light + luxury architectural wash lights
    this.screenBounceLight = new THREE.PointLight(0x88b4ff, 34, 24, 1.35);
    this.screenBounceLight.position.set(0, 3.35, -7.2);
    this.scene.add(this.screenBounceLight);

    this.setupLighting();

    this.trailer = new TrailerPlayer(
      (st) => {
        this.callbacks.onTrailerState?.(
          st.playing,
          st.muted,
          st.error,
          st.title,
          st.currentTime,
          st.duration,
        );
        this.bridge.emit({ event: "onTrailerState", data: st });
      },
      (err) => {
        this.bridge.emit({ event: "onTrailerError", data: { message: err } });
      },
    );

    this.bindEvents();
    this.bindBridge();
    this.animate();
  }

  private setupLighting(): void {
    const hemi = new THREE.HemisphereLight(0x4b4358, 0x1a0e12, 0.55);
    this.scene.add(hemi);

    const overhead = new THREE.DirectionalLight(0xffdfb0, 0.95);
    overhead.position.set(1.5, 6.8, 3.2);
    overhead.castShadow = true;
    overhead.shadow.mapSize.set(1024, 1024);
    overhead.shadow.camera.near = 0.5;
    overhead.shadow.camera.far = 20;
    overhead.shadow.bias = -0.0005;
    this.scene.add(overhead);

    // Warm wall sconce accent fills
    for (const side of [-1, 1]) {
      for (const z of [-4.5, 0.5, 5.0]) {
        const pl = new THREE.PointLight(0xffb45c, 7.5, 9.5, 1.8);
        pl.position.set(side * 6.2, 3.65, z);
        this.scene.add(pl);
      }
    }

    // Subtle cool projection beam glow near rear wall
    const projLight = new THREE.PointLight(0x7aa8ff, 3.0, 6.0, 2.0);
    projLight.position.set(0, 5.15, 7.8);
    this.scene.add(projLight);
  }

  async loadCinema(payload: LoadCinemaPayload = {}): Promise<void> {
    const modelUrl = payload.modelUrl || "./models/lumiere_auditorium.glb";
    this.hallName = payload.hallName || this.hallName;
    if (payload.quality) this.quality.apply(payload.quality, this.renderer);
    if (payload.maxTickets) this.seats.setMaxTickets(payload.maxTickets);

    const loader = new GLTFLoader();
    try {
      const gltf = await loader.loadAsync(modelUrl, (evt) => {
        if (evt.total > 0) this.callbacks.onProgress?.(evt.loaded / evt.total);
      });

      if (this.currentModel) {
        this.scene.remove(this.currentModel);
      }
      this.currentModel = gltf.scene;
      this.scene.add(gltf.scene);

      // Attach Cinema_Screen mesh to real VideoTexture trailer player
      let screenFound: THREE.Mesh | null = null;
      gltf.scene.traverse((obj) => {
        if (obj.name === "Cinema_Screen" && (obj as THREE.Mesh).isMesh) {
          screenFound = obj as THREE.Mesh;
        }
        if ((obj as THREE.Mesh).isMesh) {
          const m = obj as THREE.Mesh;
          if (obj.name.startsWith("Riser_") || obj.name === "Hall_Floor_Base" || obj.name.startsWith("Stage_")) {
            m.receiveShadow = true;
          }
          // Enforce FrontSide culling on seat/row plaques so front & back labels never mirror through each other
          if (obj.name === "Seat_Number_Plaques" || obj.name === "Row_Aisle_Markers") {
            const mat = m.material;
            if (Array.isArray(mat)) {
              mat.forEach((mm) => (mm.side = THREE.FrontSide));
            } else if (mat) {
              mat.side = THREE.FrontSide;
            }
          }
        }
      });
      if (screenFound) {
        this.trailer.attachScreen(screenFound);
      }

      const seatCount = this.seats.registerFromScene(gltf.scene);
      if (payload.seats?.length) {
        this.seats.applyBackendStates(payload.seats);
      }
      if (payload.trailerUrl) {
        this.trailer.load(payload.trailerUrl, true);
      }

      this.callbacks.onReady?.(seatCount, this.hallName);
      this.bridge.emit({
        event: "onSceneReady",
        data: { seatCount, hallName: this.hallName, quality: this.quality.quality },
      });
    } catch (err) {
      const message = `Failed to load 3D auditorium model: ${String(err)}`;
      this.callbacks.onNotice?.(message);
      this.bridge.emit({ event: "onError", data: { code: "MODEL_LOAD_FAILED", message } });
    }
  }

  setCameraMode(mode: CameraMode): void {
    const targetSeat = this.lastInspectedSeat ?? this.seats.getSelectedSeats()[0];
    this.cameraCtrl.setMode(mode, targetSeat?.worldPos);
  }

  focusSeatByCode(seatCode: string, lookAtScreen = true): void {
    const seat = this.seats.getSeatByMeshName(`Seat_${seatCode}`);
    if (seat) {
      this.lastInspectedSeat = seat;
      this.cameraCtrl.focusOnSeat(seat.worldPos, lookAtScreen);
    }
  }

  inspectSeatView(lookAtScreen: boolean): void {
    const seat = this.lastInspectedSeat ?? this.seats.getSelectedSeats()[0];
    if (!seat) {
      this.callbacks.onNotice?.("Select a seat first to preview its view.");
      return;
    }
    this.cameraCtrl.focusOnSeat(seat.worldPos, lookAtScreen);
    this.bridge.emit({
      event: "onSeatInspection",
      data: {
        seatId: seat.seatId,
        seatCode: seat.seatCode,
        mode: lookAtScreen ? "screen_view" : "seat",
      },
    });
  }

  recommendBestSeats(): void {
    const best = this.seats.recommendBestSeats(2);
    if (!best.length) {
      this.callbacks.onNotice?.("No available seats left to recommend.");
      return;
    }
    this.seats.clearSelection();
    for (const s of best) {
      this.seats.toggleSeat(s.meshName);
    }
    this.lastInspectedSeat = best[0];
    this.cameraCtrl.focusOnSeat(best[0].worldPos, true);
    const selected = this.seats.getSelectedSeats();
    this.callbacks.onSelectionChange?.(selected);
    this.callbacks.onNotice?.(`Recommended best view: ${selected.map((s) => s.seatCode).join(", ")}`);
    this.bridge.emit({
      event: "onBestSeatsRecommended",
      data: { seats: selected.map(this.serializeSeat) },
    });
  }

  clearSelection(): void {
    this.seats.clearSelection();
    this.callbacks.onSelectionChange?.([]);
  }

  loadTrailer(url: string, title?: string): void {
    this.trailer.load(url, true, title);
  }

  seekTrailer(seconds: number): void {
    this.trailer.seek(seconds);
  }

  getAllSeats(): ManagedSeat[] {
    return this.seats.getAllSeats();
  }

  getSelectedSeats(): ManagedSeat[] {
    return this.seats.getSelectedSeats();
  }

  toggleSeatByCode(seatCode: string): void {
    const res = this.seats.toggleSeat(`Seat_${seatCode}`);
    if (res.action === "selected" || res.action === "deselected") {
      this.callbacks.onSelectionChange?.(this.seats.getSelectedSeats());
    }
  }

  applySeatOverrides(records: SeatRecord[]): string[] {
    const evicted = this.seats.applyBackendStates(records);
    if (evicted.length > 0) {
      this.callbacks.onNotice?.(`Seat(s) ${evicted.join(", ")} were just reserved by another guest.`);
      this.callbacks.onSelectionChange?.(this.seats.getSelectedSeats());
    }
    return evicted;
  }

  setMaxTickets(limit: number): void {
    this.seats.setMaxTickets(limit);
  }

  playTrailer(): void {
    void this.trailer.play();
  }

  pauseTrailer(): void {
    this.trailer.pause();
  }

  setMuted(muted: boolean): void {
    this.trailer.setMuted(muted);
  }

  setScreenBrightness(val: number): void {
    this.trailer.setBrightness(val);
  }

  setQuality(q: GraphicsQuality): void {
    this.quality.apply(q, this.renderer);
  }

  private bindBridge(): void {
    this.bridge.onMessage((msg: FlutterIncomingMessage) => {
      switch (msg.type) {
        case "loadCinema":
          void this.loadCinema((msg.payload as LoadCinemaPayload) ?? {});
          break;
        case "updateSeatStates": {
          const evicted = this.seats.applyBackendStates((msg.payload as SeatRecord[]) ?? []);
          if (evicted.length > 0) {
            this.callbacks.onNotice?.(`Seat(s) ${evicted.join(", ")} are no longer available.`);
            this.callbacks.onSelectionChange?.(this.seats.getSelectedSeats());
            this.bridge.emit({ event: "onSelectionRejected", data: { evictedCodes: evicted } });
          }
          break;
        }
        case "focusSeat": {
          const p = msg.payload as { meshName?: string; seatId?: string; screenView?: boolean };
          const seat = p.meshName
            ? this.seats.getSeatByMeshName(p.meshName)
            : p.seatId
              ? this.seats.getSeatById(p.seatId)
              : undefined;
          if (seat) {
            this.lastInspectedSeat = seat;
            this.cameraCtrl.focusOnSeat(seat.worldPos, Boolean(p.screenView));
            this.bridge.emit({
              event: "onSeatInspection",
              data: this.serializeSeat(seat),
            });
          }
          break;
        }
        case "playTrailer": {
          const p = msg.payload as { url?: string } | undefined;
          if (p?.url) this.trailer.load(p.url, true);
          else void this.trailer.play();
          break;
        }
        case "pauseTrailer":
          this.trailer.pause();
          break;
        case "setMuted":
          this.trailer.setMuted(Boolean((msg.payload as { muted?: boolean })?.muted));
          break;
        case "setScreenBrightness":
          this.trailer.setBrightness(Number((msg.payload as { value?: number })?.value ?? 1.0));
          break;
        case "setCameraMode": {
          const mode = (msg.payload as { mode?: CameraMode })?.mode ?? "overview";
          this.setCameraMode(mode);
          break;
        }
        case "clearSelection":
          this.clearSelection();
          break;
        case "toggleSeat": {
          const p = msg.payload as { seatCode?: string } | undefined;
          if (p?.seatCode) {
            this.toggleSeatByCode(p.seatCode);
          }
          break;
        }
        case "setGraphicsQuality":
          this.setQuality(((msg.payload as { quality?: GraphicsQuality })?.quality) ?? "medium");
          break;
        case "recommendBestSeats":
          this.recommendBestSeats();
          break;
        case "captureSnapshot": {
          // Temporarily switch to a crisp 16:10 wide-angle panoramic overview of the ENTIRE theater
          // with glowing 3D beacon markers above every selected seat, then restore synchronously (zero flicker)!
          const prevPos = this.camera.position.clone();
          const prevQuat = this.camera.quaternion.clone();
          const prevFov = this.camera.fov;
          const prevAspect = this.camera.aspect;
          const prevTarget = this.cameraCtrl.controls.target.clone();
          const prevSize = new THREE.Vector2();
          this.renderer.getSize(prevSize);

          const snapW = 800;
          const snapH = 500;
          const tempGroup = new THREE.Group();
          const tempGeos: THREE.BufferGeometry[] = [];
          const tempMats: THREE.Material[] = [];

          // Add vivid floating beacon pins & glowing floor/seat halos on every selected seat
          const selected = this.seats.getSelectedSeats();
          const ringGeo = new THREE.RingGeometry(0.32, 0.48, 32);
          const haloMat = new THREE.MeshBasicMaterial({
            color: 0x38bdf8,
            side: THREE.DoubleSide,
            transparent: true,
            opacity: 0.95,
            depthTest: false,
          });
          const pinGeo = new THREE.ConeGeometry(0.24, 0.56, 20);
          const pinMat = new THREE.MeshBasicMaterial({
            color: 0x38bdf8,
            transparent: true,
            opacity: 0.96,
            depthTest: false,
          });
          const coreGeo = new THREE.SphereGeometry(0.14, 16, 16);
          const coreMat = new THREE.MeshBasicMaterial({
            color: 0xffffff,
            depthTest: false,
          });
          tempGeos.push(ringGeo, pinGeo, coreGeo);
          tempMats.push(haloMat, pinMat, coreMat);

          for (const s of selected) {
            const p = s.worldPos;
            const ring = new THREE.Mesh(ringGeo, haloMat);
            ring.rotation.x = -Math.PI / 2;
            ring.position.set(p.x, p.y + 0.62, p.z);
            ring.renderOrder = 999;

            const pin = new THREE.Mesh(pinGeo, pinMat);
            pin.rotation.x = Math.PI; // point downward at seat
            pin.position.set(p.x, p.y + 1.38, p.z);
            pin.renderOrder = 1000;

            const core = new THREE.Mesh(coreGeo, coreMat);
            core.position.set(p.x, p.y + 1.62, p.z);
            core.renderOrder = 1001;

            tempGroup.add(ring, pin, core);
          }
          if (selected.length > 0) {
            this.scene.add(tempGroup);
          }

          // Wide architectural overview showing screen + all rows A–G cleanly
          this.renderer.setSize(snapW, snapH, false);
          this.camera.aspect = snapW / snapH;
          this.camera.fov = 58;
          this.camera.position.set(0.0, 5.85, 7.85);
          this.camera.lookAt(0.0, 1.55, -2.8);
          this.camera.updateProjectionMatrix();

          this.renderer.render(this.scene, this.camera);
          const dataUrl = this.renderer.domElement.toDataURL("image/jpeg", 0.78);

          // Clean up temporary beacons & restore user's exact live camera & canvas size
          if (selected.length > 0) {
            this.scene.remove(tempGroup);
          }
          tempGeos.forEach((g) => g.dispose());
          tempMats.forEach((m) => m.dispose());

          this.renderer.setSize(prevSize.x, prevSize.y, false);
          this.camera.aspect = prevAspect;
          this.camera.fov = prevFov;
          this.camera.position.copy(prevPos);
          this.camera.quaternion.copy(prevQuat);
          this.cameraCtrl.controls.target.copy(prevTarget);
          this.camera.updateProjectionMatrix();
          this.renderer.render(this.scene, this.camera);

          this.bridge.emit({
            event: "onSnapshotReady",
            data: { dataUrl },
          });
          break;
        }
      }
    });
  }

  private bindEvents(): void {
    const dom = this.renderer.domElement;
    dom.addEventListener("pointerdown", this.onPointerDown);
    dom.addEventListener("pointerup", this.onPointerUp);
    dom.addEventListener("pointermove", this.onPointerMove);
    window.addEventListener("resize", this.onResize);
    document.addEventListener("visibilitychange", this.onVisibility);
  }

  private onVisibility = (): void => {
    if (document.hidden) {
      this.trailer.pause();
    }
  };

  private onResize = (): void => {
    const w = Math.max(1, this.container.clientWidth);
    const h = Math.max(1, this.container.clientHeight);
    const aspect = w / h;
    this.camera.aspect = aspect;
    this.camera.fov = aspect < 0.85 ? 74 : aspect < 1.1 ? 60 : 48;
    this.camera.updateProjectionMatrix();
    this.renderer.setSize(w, h);
  };

  private onPointerDown = (e: PointerEvent): void => {
    this.pointerDownPos = { x: e.clientX, y: e.clientY };
  };

  private onPointerMove = (e: PointerEvent): void => {
    if (e.pointerType !== "mouse") return;
    const hit = this.pickSeat(e.clientX, e.clientY);
    this.seats.setHovered(hit);
    this.renderer.domElement.style.cursor = hit ? "pointer" : "grab";
  };

  private onPointerUp = (e: PointerEvent): void => {
    const dx = e.clientX - this.pointerDownPos.x;
    const dy = e.clientY - this.pointerDownPos.y;
    // Ignore drag gestures used for orbiting
    if (Math.hypot(dx, dy) > 8) return;

    const hitMeshName = this.pickSeat(e.clientX, e.clientY);
    if (!hitMeshName) return;

    const res = this.seats.toggleSeat(hitMeshName);
    if (res.action === "selected" && res.seat) {
      this.lastInspectedSeat = res.seat;
      this.callbacks.onSelectionChange?.(this.seats.getSelectedSeats());
      this.bridge.emit({
        event: "onSeatSelected",
        data: this.serializeSeat(res.seat),
      });
    } else if (res.action === "deselected" && res.seat) {
      this.callbacks.onSelectionChange?.(this.seats.getSelectedSeats());
      this.bridge.emit({
        event: "onSeatDeselected",
        data: this.serializeSeat(res.seat),
      });
    } else {
      const label = res.seat ? `${res.seat.seatCode} (${res.seat.status})` : "seat";
      const msg = res.reason === "MAX_TICKETS_REACHED"
        ? "Maximum ticket limit reached."
        : `Seat ${label} cannot be selected.`;
      this.callbacks.onNotice?.(msg);
      this.bridge.emit({
        event: "onSelectionRejected",
        data: { reason: res.reason, seatCode: res.seat?.seatCode },
      });
    }
  };

  private pickSeat(clientX: number, clientY: number): string | null {
    const rect = this.renderer.domElement.getBoundingClientRect();
    this.pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
    this.pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
    this.raycaster.setFromCamera(this.pointer, this.camera);
    const hits = this.raycaster.intersectObjects(this.seats.getPickables(), false);
    if (!hits.length) return null;
    return (hits[0].object.userData.seatMeshName as string | undefined) ?? null;
  }

  private serializeSeat = (s: ManagedSeat) => ({
    seatId: s.seatId,
    seatCode: s.seatCode,
    meshName: s.meshName,
    rowLabel: s.rowLabel,
    seatNumber: s.seatNumber,
    category: s.category,
    pricePaise: s.pricePaise,
    status: s.status,
    isAccessible: s.isAccessible,
  });

  private animate = (): void => {
    if (this.disposed) return;
    this.rafId = requestAnimationFrame(this.animate);
    const delta = Math.min(this.clock.getDelta(), 0.05);
    const elapsed = this.clock.elapsedTime;

    this.cameraCtrl.update(delta);
    this.seats.updateAnimations(elapsed);
    this.trailer.updateDynamicLight(
      performance.now(),
      this.quality.preset.sampleIntervalMs,
      this.screenBounceLight,
      this.quality.preset.dynamicScreenLight,
    );
    this.renderer.render(this.scene, this.camera);

    // Lightweight FPS telemetry (emits twice per second)
    this.fpsFrames += 1;
    const now = performance.now();
    if (now - this.fpsLastTime >= 500) {
      const fps = Math.round((this.fpsFrames * 1000) / (now - this.fpsLastTime));
      this.callbacks.onFps?.(fps);
      this.fpsFrames = 0;
      this.fpsLastTime = now;
    }
  };

  dispose(): void {
    this.disposed = true;
    cancelAnimationFrame(this.rafId);
    const dom = this.renderer.domElement;
    dom.removeEventListener("pointerdown", this.onPointerDown);
    dom.removeEventListener("pointerup", this.onPointerUp);
    dom.removeEventListener("pointermove", this.onPointerMove);
    window.removeEventListener("resize", this.onResize);
    document.removeEventListener("visibilitychange", this.onVisibility);
    this.trailer.dispose();
    this.seats.dispose();
    this.cameraCtrl.dispose();
    this.renderer.dispose();
  }
}
