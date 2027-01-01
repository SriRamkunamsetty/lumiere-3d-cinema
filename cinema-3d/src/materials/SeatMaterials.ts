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
    color: 0x2563eb,
    emissive: 0x38bdf8,
    emissiveIntensity: 1.05,
    roughness: 0.34,
  },
  booked: {
    color: 0x8f242c,
    emissive: 0x3b090d,
    emissiveIntensity: 0.24,
    roughness: 0.85,
  },
  held: {
    color: 0xd99226,
    emissive: 0x6b4308,
    emissiveIntensity: 0.36,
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
  isBestSeat = false,
  hasAnySelection = false,
): void {
  // Selected seat ALWAYS shines brightly above everything else!
  if (isSelected) {
    const v = STATUS_VISUALS.selected;
    mat.color.setHex(v.color);
    mat.emissive.setHex(v.emissive);
    mat.emissiveIntensity = isHovered ? v.emissiveIntensity + 0.18 : v.emissiveIntensity;
    mat.roughness = v.roughness;
    return;
  }

  // Focus mode: when the customer selects 1+ seats, ALL remaining seats quiet down cleanly
  // (no competing sky-blue Best Seats glow or loud emissives) so ONLY selected seats stand out!
  if (hasAnySelection) {
    if (status === "booked") {
      mat.color.setHex(0x4b2025);
      mat.emissive.setHex(0x000000);
      mat.emissiveIntensity = 0.0;
      mat.roughness = 0.92;
      return;
    }
    if (status === "held") {
      mat.color.setHex(0x524228);
      mat.emissive.setHex(0x000000);
      mat.emissiveIntensity = 0.0;
      mat.roughness = 0.88;
      return;
    }
    // Calm muted neutral matte slate for all other available/unavailable seats
    mat.color.setHex(isHovered ? 0x4b5563 : 0x2a2e36);
    mat.emissive.setHex(isHovered ? 0x1e293b : 0x000000);
    mat.emissiveIntensity = isHovered ? 0.18 : 0.0;
    mat.roughness = 0.9;
    return;
  }

  // Idle state (nothing selected yet): show rich luxury tones + soft glowing Best Seats
  if (status === "available") {
    if (isBestSeat) {
      mat.color.setHex(0x55b8ff);
      mat.emissive.setHex(0x289bff);
      mat.emissiveIntensity = isHovered ? 0.68 : 0.44;
      mat.roughness = 0.46;
      return;
    }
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
