import type { SeatStatus } from "../types";

export interface TrailerMeta {
  url: string;
  title: string;
  updatedAt: string;
}

export interface RemoteSeatOverride {
  status: SeatStatus;
  owner?: string;
  expiresAt?: number;
  bookingCode?: string;
}

export type SeatMapSnapshot = Record<string, RemoteSeatOverride>;

/**
 * Real-time sync transport connecting the 3D Cinema Viewer to:
 * 1) Local Vite SSE + BroadcastChannel + `/api/*` endpoints out of the box.
 * 2) Configurable host URL via `?api=` query param when embedded in Flutter/mobile.
 */
export class RealtimeClient {
  readonly clientId: string;
  private es: EventSource | null = null;
  private bc: BroadcastChannel | null = null;
  private apiBase: string;
  private onTrailer?: (meta: TrailerMeta) => void;
  private onSeats?: (snapshot: SeatMapSnapshot) => void;

  constructor(
    callbacks: {
      onTrailer?: (meta: TrailerMeta) => void;
      onSeats?: (snapshot: SeatMapSnapshot) => void;
    },
    apiBase = "",
  ) {
    this.apiBase = apiBase;
    this.onTrailer = callbacks.onTrailer;
    this.onSeats = callbacks.onSeats;
    this.clientId =
      sessionStorage.getItem("lumiere_client_id") ||
      `guest-${Math.random().toString(36).slice(2, 10)}`;
    sessionStorage.setItem("lumiere_client_id", this.clientId);

    this.connect();
  }

  private connect(): void {
    // 1. Cross-tab instant broadcast inside same browser
    try {
      this.bc = new BroadcastChannel("lumiere_realtime");
      this.bc.onmessage = (evt) => {
        const msg = evt.data as { type: string; data: unknown };
        if (msg?.type === "trailer-updated" && msg.data) {
          this.onTrailer?.(msg.data as TrailerMeta);
        } else if (msg?.type === "seats-updated" && msg.data) {
          this.onSeats?.(msg.data as SeatMapSnapshot);
        }
      };
    } catch {
      // ignore unsupported environments
    }

    // 2. Real server-sent events from Vite middleware (survives refreshes & syncs across devices/windows)
    try {
      this.es = new EventSource(`${this.apiBase}/api/events`);
      this.es.addEventListener("trailer-updated", (evt) => {
        const meta = JSON.parse((evt as MessageEvent).data) as TrailerMeta;
        this.onTrailer?.(meta);
      });
      this.es.addEventListener("seats-updated", (evt) => {
        const snap = JSON.parse((evt as MessageEvent).data) as SeatMapSnapshot;
        this.onSeats?.(snap);
      });
    } catch {
      // static production build without dev server — rely on Flutter bridge / Supabase
    }
  }

  async updateSeats(params: {
    showId: string;
    seatCodes: string[];
    status: SeatStatus;
    holdSeconds?: number;
    bookingCode?: string;
  }): Promise<{ ok: boolean; blocked?: string[]; seats?: SeatMapSnapshot }> {
    const res = await fetch(`${this.apiBase}/api/seats/update`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        ...params,
        owner: this.clientId,
      }),
    });
    const json = (await res.json()) as {
      ok: boolean;
      blocked?: string[];
      seats?: SeatMapSnapshot;
    };
    if (json.ok && json.seats) {
      this.bc?.postMessage({ type: "seats-updated", data: json.seats });
    }
    return json;
  }

  async uploadTrailerFile(file: File, title: string): Promise<TrailerMeta> {
    const res = await fetch(`${this.apiBase}/api/upload-trailer`, {
      method: "POST",
      headers: {
        "X-Filename": file.name,
        "X-Title": title || file.name.replace(/\.[^.]+$/, ""),
      },
      body: file,
    });
    const json = (await res.json()) as { ok: boolean; trailer?: TrailerMeta; error?: string };
    if (!json.ok || !json.trailer) {
      throw new Error(json.error || "Trailer upload failed");
    }
    this.bc?.postMessage({ type: "trailer-updated", data: json.trailer });
    return json.trailer;
  }

  async setTrailerUrl(url: string, title: string): Promise<TrailerMeta> {
    const res = await fetch(`${this.apiBase}/api/set-trailer`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ url, title }),
    });
    const json = (await res.json()) as { ok: boolean; trailer?: TrailerMeta; error?: string };
    if (!json.ok || !json.trailer) {
      throw new Error(json.error || "Failed to update trailer URL");
    }
    this.bc?.postMessage({ type: "trailer-updated", data: json.trailer });
    return json.trailer;
  }

  dispose(): void {
    this.es?.close();
    this.bc?.close();
  }
}
