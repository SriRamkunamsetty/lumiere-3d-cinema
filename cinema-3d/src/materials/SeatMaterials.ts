import type { SeatCategory, SeatStatus } from "../types";
import * as THREE from "three";

const CATEGORY_BASE: Record<SeatCategory, number> = {
  regular: 0x263344,
  premium: 0x5c202c,
  vip: 0x7b1d2e,
  recliner: 0x4b2f21,
  accessible: 0x1d5278,
};

export const STATUS_VISUALS: Record<
  SeatStatus | "selected",
  { color: number; emissive: number; emissiveIntensity: number; roughness: number }
> = {
  available: {
    color: 0x2d7a52,
    emissive: 0x0b3520,
    emissiveIntensity: 0.22,
    roughness: 0.72,
  },
  selected: {
    color: 0x2c8cff,
    emissive: 0x1e6fff,
    emissiveIntensity: 0.78,
    roughness: 0.42,
  },
  booked: {
    color: 0x8f242c,
    emissive: 0x3b090d,
    emissiveIntensity: 0.26,
    roughness: 0.85,
  },
  held: {
    color: 0xd99226,
    emissive: 0x6b4308,
    emissiveIntensity: 0.38,
    roughness: 0.62,
  },
  unavailable: {
    color: 0x3a3c42,
    emissive: 0x000000,
    emissiveIntensity: 0.0,
    roughness: 0.92,
  },
};

export function createUpholsteryMaterial(category: SeatCategory): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: new THREE.Color(CATEGORY_BASE[category]),
    roughness: category === "recliner" ? 0.38 : 0.72,
    metalness: 0.04,
    emissive: new THREE.Color(0x0b3520),
    emissiveIntensity: 0.14,
  });
}

export function applySeatStateToMaterial(
  mat: THREE.MeshStandardMaterial,
  status: SeatStatus,
  isSelected: boolean,
  category: SeatCategory,
  isHovered: boolean,
): void {
  if (isSelected) {
    const v = STATUS_VISUALS.selected;
    mat.color.setHex(v.color);
    mat.emissive.setHex(v.emissive);
    mat.emissiveIntensity = isHovered ? v.emissiveIntensity + 0.18 : v.emissiveIntensity;
    mat.roughness = v.roughness;
    return;
  }

  if (status === "available") {
    // Blend luxury category velvet with subtle green availability glow so the auditorium stays photorealistic
    const cat = new THREE.Color(CATEGORY_BASE[category]);
    const availTint = new THREE.Color(STATUS_VISUALS.available.color);
    mat.color.copy(cat).lerp(availTint, isHovered ? 0.48 : 0.22);
    mat.emissive.setHex(STATUS_VISUALS.available.emissive);
    mat.emissiveIntensity = isHovered ? 0.42 : 0.14;
    mat.roughness = category === "recliner" ? 0.38 : 0.72;
    return;
  }

  const v = STATUS_VISUALS[status];
  mat.color.setHex(v.color);
  mat.emissive.setHex(v.emissive);
  mat.emissiveIntensity = v.emissiveIntensity;
  mat.roughness = v.roughness;
}
