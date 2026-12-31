import type { GraphicsQuality } from "../types";
import type * as THREE from "three";

export interface QualityPreset {
  pixelRatio: number;
  shadows: boolean;
  dynamicScreenLight: boolean;
  sampleIntervalMs: number;
  envMapSize: number;
}

const PRESETS: Record<GraphicsQuality, QualityPreset> = {
  low: {
    pixelRatio: 1.0,
    shadows: false,
    dynamicScreenLight: false,
    sampleIntervalMs: 500,
    envMapSize: 128,
  },
  medium: {
    pixelRatio: Math.min(window.devicePixelRatio || 1, 1.5),
    shadows: true,
    dynamicScreenLight: true,
    sampleIntervalMs: 180,
    envMapSize: 256,
  },
  high: {
    pixelRatio: Math.min(window.devicePixelRatio || 1, 2.0),
    shadows: true,
    dynamicScreenLight: true,
    sampleIntervalMs: 100,
    envMapSize: 512,
  },
};

export class QualityManager {
  private current: GraphicsQuality = "medium";

  constructor() {
    this.current = this.detectInitialQuality();
  }

  private detectInitialQuality(): GraphicsQuality {
    const isMobile = /Android|iPhone|iPad|iPod/i.test(navigator.userAgent);
    const cores = navigator.hardwareConcurrency || 4;
    if (isMobile && cores <= 4) return "low";
    if (isMobile) return "medium";
    return "high";
  }

  get quality(): GraphicsQuality {
    return this.current;
  }

  get preset(): QualityPreset {
    return PRESETS[this.current];
  }

  apply(quality: GraphicsQuality, renderer: THREE.WebGLRenderer): QualityPreset {
    this.current = quality;
    const p = PRESETS[quality];
    renderer.setPixelRatio(p.pixelRatio);
    renderer.shadowMap.enabled = p.shadows;
    return p;
  }
}
