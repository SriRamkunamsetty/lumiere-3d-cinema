import * as THREE from "three";

export interface TrailerState {
  loaded: boolean;
  playing: boolean;
  muted: boolean;
  error: string | null;
  url: string | null;
  title: string;
  currentTime: number;
  duration: number;
  brightness: number;
}

const SCREEN_ASPECT = 10.4 / 4.35; // 2.39:1 CinemaScope physical screen

export class TrailerPlayer {
  private video: HTMLVideoElement;
  private texture: THREE.VideoTexture;
  private sampleCanvas: HTMLCanvasElement;
  private sampleCtx: CanvasRenderingContext2D | null;
  private lastSampleAt = 0;
  private targetBounceColor = new THREE.Color(0x8aa8d8);
  private currentBounceColor = new THREE.Color(0x8aa8d8);
  private screenMesh: THREE.Mesh | null = null;
  private screenMat: THREE.MeshStandardMaterial | null = null;
  private state: TrailerState = {
    loaded: false,
    playing: false,
    muted: true,
    error: null,
    url: null,
    title: "Lumiere Screening",
    currentTime: 0,
    duration: 0,
    brightness: 1.0,
  };
  private onStateChange?: (state: TrailerState) => void;
  private onError?: (msg: string) => void;

  constructor(
    onStateChange?: (state: TrailerState) => void,
    onError?: (msg: string) => void,
  ) {
    this.onStateChange = onStateChange;
    this.onError = onError;

    this.video = document.createElement("video");
    this.video.crossOrigin = "anonymous";
    this.video.playsInline = true;
    this.video.setAttribute("playsinline", "true");
    this.video.setAttribute("webkit-playsinline", "true");
    this.video.loop = true;
    this.video.muted = true;
    this.video.preload = "auto";

    this.texture = new THREE.VideoTexture(this.video);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.texture.minFilter = THREE.LinearFilter;
    this.texture.magFilter = THREE.LinearFilter;
    this.texture.generateMipmaps = false;

    this.sampleCanvas = document.createElement("canvas");
    this.sampleCanvas.width = 16;
    this.sampleCanvas.height = 9;
    this.sampleCtx = this.sampleCanvas.getContext("2d", { willReadFrequently: true });

    this.video.addEventListener("loadedmetadata", () => {
      this.state.loaded = true;
      this.state.duration = Number.isFinite(this.video.duration) ? this.video.duration : 0;
      this.state.error = null;
      this.applyAspectRatio();
      this.emitState();
    });
    this.video.addEventListener("timeupdate", () => {
      this.state.currentTime = this.video.currentTime;
      if (Number.isFinite(this.video.duration)) this.state.duration = this.video.duration;
      this.emitState();
    });
    this.video.addEventListener("playing", () => {
      this.state.playing = true;
      this.state.error = null;
      this.emitState();
    });
    this.video.addEventListener("pause", () => {
      this.state.playing = false;
      this.emitState();
    });
    this.video.addEventListener("error", () => {
      const msg = "Unable to load trailer stream. Check authorized video URL or network CORS policy.";
      this.state.error = msg;
      this.state.playing = false;
      this.emitState();
      this.onError?.(msg);
    });
  }

  attachScreen(mesh: THREE.Mesh): void {
    this.screenMesh = mesh;
    this.screenMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(0x0b0b0e),
      emissive: new THREE.Color(0xffffff),
      emissiveMap: this.texture,
      emissiveIntensity: this.state.brightness,
      roughness: 0.48,
      metalness: 0.0,
      toneMapped: true,
    });
    // Ensure texture coordinates match Blender glTF planar UVs (flipY false for glTF UVs)
    this.texture.flipY = false;
    this.screenMesh.material = this.screenMat;
    this.drawIdlePosterCanvas();
  }

  private drawIdlePosterCanvas(): void {
    if (!this.screenMat) return;
    const c = document.createElement("canvas");
    c.width = 1024;
    c.height = 428;
    const ctx = c.getContext("2d");
    if (!ctx) return;
    const g = ctx.createRadialGradient(512, 214, 40, 512, 214, 580);
    g.addColorStop(0, "#2b1620");
    g.addColorStop(0.6, "#111015");
    g.addColorStop(1, "#070709");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, c.width, c.height);

    ctx.strokeStyle = "rgba(212, 175, 102, 0.35)";
    ctx.lineWidth = 2;
    ctx.strokeRect(36, 36, c.width - 72, c.height - 72);

    ctx.fillStyle = "#d4af66";
    ctx.font = "600 44px Georgia, serif";
    ctx.textAlign = "center";
    ctx.fillText("LUMIERE CINEMAS", 512, 198);

    ctx.fillStyle = "rgba(255,255,255,0.68)";
    ctx.font = "400 18px system-ui, sans-serif";
    ctx.fillText("SELECT A SHOWTIME OR TAP PLAY TO STREAM OFFICIAL TRAILER", 512, 246);

    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.flipY = false;
    if (!this.state.loaded) {
      this.screenMat.emissiveMap = tex;
      this.screenMat.needsUpdate = true;
    }
  }

  load(url: string, autoPlay = true, title?: string): void {
    if (!url) return;
    this.state.url = url;
    if (title) this.state.title = title;
    this.state.error = null;
    this.state.loaded = false;
    this.state.currentTime = 0;
    this.state.duration = 0;
    this.video.src = url;
    this.video.load();
    if (this.screenMat) {
      this.screenMat.emissiveMap = this.texture;
      this.screenMat.needsUpdate = true;
    }
    if (autoPlay) {
      void this.play();
    } else {
      this.emitState();
    }
  }

  seek(seconds: number): void {
    if (!Number.isFinite(this.video.duration) || this.video.duration <= 0) return;
    this.video.currentTime = THREE.MathUtils.clamp(seconds, 0, this.video.duration);
    this.state.currentTime = this.video.currentTime;
    this.emitState();
  }

  private applyAspectRatio(): void {
    const vw = this.video.videoWidth || 16;
    const vh = this.video.videoHeight || 9;
    const videoAspect = vw / vh;
    // Preserve exact aspect ratio inside Cinema_Screen without stretching (black pillarbox/letterbox)
    if (videoAspect < SCREEN_ASPECT) {
      const scaleX = SCREEN_ASPECT / videoAspect;
      this.texture.repeat.set(scaleX, 1);
      this.texture.offset.set(-(scaleX - 1) / 2, 0);
      this.texture.wrapS = THREE.ClampToEdgeWrapping;
      this.texture.wrapT = THREE.ClampToEdgeWrapping;
    } else {
      const scaleY = videoAspect / SCREEN_ASPECT;
      this.texture.repeat.set(1, scaleY);
      this.texture.offset.set(0, -(scaleY - 1) / 2);
      this.texture.wrapS = THREE.ClampToEdgeWrapping;
      this.texture.wrapT = THREE.ClampToEdgeWrapping;
    }
    this.texture.needsUpdate = true;
  }

  async play(): Promise<void> {
    if (!this.state.url) return;
    try {
      await this.video.play();
      this.state.playing = true;
      this.state.error = null;
      this.emitState();
    } catch {
      // Autoplay policies may require muted start
      this.video.muted = true;
      this.state.muted = true;
      try {
        await this.video.play();
        this.state.playing = true;
        this.emitState();
      } catch (err) {
        const msg = "Tap play to start trailer playback.";
        this.state.error = msg;
        this.emitState();
        this.onError?.(`${msg} (${String(err)})`);
      }
    }
  }

  pause(): void {
    this.video.pause();
    this.state.playing = false;
    this.emitState();
  }

  setMuted(muted: boolean): void {
    this.video.muted = muted;
    this.state.muted = muted;
    this.emitState();
  }

  setBrightness(value: number): void {
    this.state.brightness = THREE.MathUtils.clamp(value, 0.35, 1.8);
    if (this.screenMat) {
      this.screenMat.emissiveIntensity = this.state.brightness;
    }
    this.emitState();
  }

  getState(): TrailerState {
    return { ...this.state };
  }

  updateDynamicLight(
    nowMs: number,
    sampleIntervalMs: number,
    bounceLight: THREE.PointLight,
    enabled: boolean,
  ): void {
    if (!enabled || !this.state.playing || this.video.readyState < 2 || !this.sampleCtx) {
      return;
    }
    if (nowMs - this.lastSampleAt >= sampleIntervalMs) {
      this.lastSampleAt = nowMs;
      try {
        this.sampleCtx.drawImage(this.video, 0, 0, 16, 9);
        const data = this.sampleCtx.getImageData(0, 0, 16, 9).data;
        let r = 0, g = 0, b = 0;
        const px = 16 * 9;
        for (let i = 0; i < data.length; i += 4) {
          r += data[i];
          g += data[i + 1];
          b += data[i + 2];
        }
        r = r / px / 255;
        g = g / px / 255;
        b = b / px / 255;
        const luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        this.targetBounceColor.setRGB(
          Math.max(0.18, r * 1.15),
          Math.max(0.18, g * 1.15),
          Math.max(0.24, b * 1.15),
        );
        const targetIntensity = (12 + luma * 38) * this.state.brightness;
        bounceLight.intensity = THREE.MathUtils.lerp(bounceLight.intensity, targetIntensity, 0.14);
      } catch {
        // Tainted canvas if remote server lacks CORS headers — degrade gracefully
      }
    }
    this.currentBounceColor.lerp(this.targetBounceColor, 0.08);
    bounceLight.color.copy(this.currentBounceColor);
  }

  private emitState(): void {
    this.onStateChange?.(this.getState());
  }

  dispose(): void {
    this.video.pause();
    this.video.removeAttribute("src");
    this.video.load();
    this.texture.dispose();
    this.screenMat?.dispose();
  }
}
