import { applySeatStateToMaterial, createUpholsteryMaterial } from "../materials/SeatMaterials";
import type { SeatCategory, SeatRecord, SeatStatus } from "../types";
import * as THREE from "three";

export interface ManagedSeat {
  meshName: string;
  seatCode: string;
  seatId: string;
  rowLabel: string;
  seatNumber: number;
  category: SeatCategory;
  pricePaise: number;
  status: SeatStatus;
  isAccessible: boolean;
  rootObject: THREE.Object3D;
  upholsteryMat: THREE.MeshStandardMaterial;
  worldPos: THREE.Vector3;
  baseScale: THREE.Vector3;
  currentGlowBoost: number;
}

const DEFAULT_PRICES: Record<SeatCategory, number> = {
  regular: 32000,
  premium: 48000,
  vip: 72000,
  recliner: 115000,
  accessible: 32000,
};

const PRIORITY_BEST_SEATS = new Set([
  "D4", "D5", "D6", "D7",
  "E4", "E5", "E6", "E7",
]);

export class SeatManager {
  private seatsByMesh = new Map<string, ManagedSeat>();
  private seatsById = new Map<string, ManagedSeat>();
  private pickableMeshes: THREE.Mesh[] = [];
  private selectedMeshNames = new Set<string>();
  private hoveredMeshName: string | null = null;
  private maxTickets = 10;

  registerFromScene(root: THREE.Object3D): number {
    this.seatsByMesh.clear();
    this.seatsById.clear();
    this.pickableMeshes = [];

    const seatNodes: THREE.Object3D[] = [];
    root.traverse((obj) => {
      if (/^Seat_[A-Z]\d+$/i.test(obj.name)) {
        seatNodes.push(obj);
      }
    });

    for (const node of seatNodes) {
      const meshName = node.name;
      const seatCode = meshName.replace(/^Seat_/i, "");
      const rowMatch = seatCode.match(/^([A-Z])(\d+)$/i);
      const rowLabel = rowMatch ? rowMatch[1].toUpperCase() : "A";
      const seatNumber = rowMatch ? parseInt(rowMatch[2], 10) : 1;

      const userCat = (node.userData?.category as SeatCategory | undefined) ?? this.inferCategory(rowLabel, seatNumber);
      const upholsteryMat = createUpholsteryMaterial(userCat);

      node.traverse((child) => {
        if ((child as THREE.Mesh).isMesh) {
          const m = child as THREE.Mesh;
          m.userData.seatMeshName = meshName;
          m.castShadow = true;
          m.receiveShadow = true;
          this.pickableMeshes.push(m);

          const matObj = m.material;
          const matName = Array.isArray(matObj) ? matObj[0]?.name ?? "" : matObj?.name ?? "";
          if (matName.startsWith("Mat_Seat_") || (!matName.includes("Black") && !matName.includes("Brass") && m === node)) {
            m.material = upholsteryMat;
          }
        }
      });

      const worldPos = new THREE.Vector3();
      node.getWorldPosition(worldPos);

      const managed: ManagedSeat = {
        meshName,
        seatCode,
        seatId: `local-${seatCode}`,
        rowLabel,
        seatNumber,
        category: userCat,
        pricePaise: DEFAULT_PRICES[userCat],
        status: "available",
        isAccessible: userCat === "accessible",
        rootObject: node,
        upholsteryMat,
        worldPos,
        baseScale: node.scale.clone(),
        currentGlowBoost: 0,
      };
      this.seatsByMesh.set(meshName, managed);
      this.seatsById.set(managed.seatId, managed);
    }

    this.refreshAllVisuals();
    return this.seatsByMesh.size;
  }

  private inferCategory(row: string, seatNumber: number): SeatCategory {
    if (row === "A" && (seatNumber === 1 || seatNumber === 10)) return "accessible";
    if (row === "A" || row === "B") return "regular";
    if (row === "C" || row === "D") return "premium";
    if (row === "E" || row === "F") return "vip";
    return "recliner";
  }

  setMaxTickets(limit: number): void {
    this.maxTickets = Math.max(1, limit);
  }

  getPickables(): THREE.Mesh[] {
    return this.pickableMeshes;
  }

  getAllSeats(): ManagedSeat[] {
    return Array.from(this.seatsByMesh.values());
  }

  getSeatByMeshName(meshName: string): ManagedSeat | undefined {
    return this.seatsByMesh.get(meshName);
  }

  getSeatById(seatId: string): ManagedSeat | undefined {
    return this.seatsById.get(seatId);
  }

  getSelectedSeats(): ManagedSeat[] {
    return Array.from(this.selectedMeshNames)
      .map((n) => this.seatsByMesh.get(n))
      .filter((s): s is ManagedSeat => Boolean(s));
  }

  applyBackendStates(records: SeatRecord[]): string[] {
    const evictedCodes: string[] = [];
    for (const rec of records) {
      const seat = this.seatsByMesh.get(rec.meshName) ?? this.seatsByMesh.get(`Seat_${rec.seatCode}`);
      if (!seat) continue;
      this.seatsById.delete(seat.seatId);
      seat.seatId = rec.seatId;
      seat.category = rec.category;
      seat.pricePaise = rec.pricePaise;
      seat.status = rec.status;
      seat.isAccessible = Boolean(rec.isAccessible ?? rec.category === "accessible");
      this.seatsById.set(seat.seatId, seat);

      if (
        this.selectedMeshNames.has(seat.meshName) &&
        seat.status !== "available" &&
        !rec.heldByCurrentUser
      ) {
        this.selectedMeshNames.delete(seat.meshName);
        evictedCodes.push(seat.seatCode);
      }
    }
    this.refreshAllVisuals();
    return evictedCodes;
  }

  toggleSeat(meshName: string): {
    action: "selected" | "deselected" | "rejected";
    seat?: ManagedSeat;
    reason?: string;
  } {
    const seat = this.seatsByMesh.get(meshName);
    if (!seat) return { action: "rejected", reason: "UNKNOWN_SEAT" };

    if (this.selectedMeshNames.has(meshName)) {
      this.selectedMeshNames.delete(meshName);
      this.refreshAllVisuals();
      return { action: "deselected", seat };
    }

    if (seat.status !== "available") {
      return { action: "rejected", seat, reason: `SEAT_${seat.status.toUpperCase()}` };
    }

    if (this.selectedMeshNames.size >= this.maxTickets) {
      return { action: "rejected", seat, reason: "MAX_TICKETS_REACHED" };
    }

    this.selectedMeshNames.add(meshName);
    this.refreshAllVisuals();
    return { action: "selected", seat };
  }

  clearSelection(): void {
    if (this.selectedMeshNames.size === 0) return;
    this.selectedMeshNames.clear();
    this.refreshAllVisuals();
  }

  setHovered(meshName: string | null): void {
    if (this.hoveredMeshName === meshName) return;
    const prev = this.hoveredMeshName;
    this.hoveredMeshName = meshName;
    if (prev) {
      const pSeat = this.seatsByMesh.get(prev);
      if (pSeat) this.refreshVisual(pSeat);
    }
    if (meshName) {
      const nSeat = this.seatsByMesh.get(meshName);
      if (nSeat) this.refreshVisual(nSeat);
    }
  }

  recommendBestSeats(count = 2, preferredCategory?: SeatCategory): ManagedSeat[] {
    const available = this.getAllSeats().filter(
      (s) => s.status === "available" && (!preferredCategory || s.category === preferredCategory),
    );
    const scored = available
      .map((s) => {
        const dx = Math.abs(s.worldPos.x);
        const dz = Math.abs(s.worldPos.z - 0.8);
        return { seat: s, score: dx * 1.4 + dz * 0.9 };
      })
      .sort((a, b) => a.score - b.score);

    return scored.slice(0, count).map((x) => x.seat);
  }

  updateAnimations(elapsedSec: number): void {
    const pulse = 0.5 + 0.5 * Math.sin(elapsedSec * 3.0);
    for (const seat of this.seatsByMesh.values()) {
      const isSelected = this.selectedMeshNames.has(seat.meshName);
      const isHovered = this.hoveredMeshName === seat.meshName;
      const targetScale = isSelected ? 1.065 : isHovered && seat.status === "available" ? 1.022 : 1.0;
      seat.rootObject.scale.x = THREE.MathUtils.lerp(seat.rootObject.scale.x, seat.baseScale.x * targetScale, 0.16);
      seat.rootObject.scale.y = THREE.MathUtils.lerp(seat.rootObject.scale.y, seat.baseScale.y * targetScale, 0.16);
      seat.rootObject.scale.z = THREE.MathUtils.lerp(seat.rootObject.scale.z, seat.baseScale.z * targetScale, 0.16);

      if (isSelected) {
        seat.upholsteryMat.emissiveIntensity = 0.95 + pulse * 0.25;
      }
    }
  }

  private refreshAllVisuals(): void {
    const hasAnySelection = this.selectedMeshNames.size > 0;
    for (const seat of this.seatsByMesh.values()) {
      applySeatStateToMaterial(
        seat.upholsteryMat,
        seat.status,
        this.selectedMeshNames.has(seat.meshName),
        seat.category,
        this.hoveredMeshName === seat.meshName,
        PRIORITY_BEST_SEATS.has(seat.seatCode),
        hasAnySelection,
      );
    }
  }

  private refreshVisual(seat: ManagedSeat): void {
    applySeatStateToMaterial(
      seat.upholsteryMat,
      seat.status,
      this.selectedMeshNames.has(seat.meshName),
      seat.category,
      this.hoveredMeshName === seat.meshName,
      PRIORITY_BEST_SEATS.has(seat.seatCode),
      this.selectedMeshNames.size > 0,
    );
  }

  dispose(): void {
    for (const seat of this.seatsByMesh.values()) {
      seat.upholsteryMat.dispose();
    }
    this.seatsByMesh.clear();
    this.seatsById.clear();
  }
}
