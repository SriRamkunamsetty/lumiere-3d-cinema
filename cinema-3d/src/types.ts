export type SeatStatus = "available" | "held" | "booked" | "unavailable";
export type SeatCategory = "regular" | "premium" | "vip" | "recliner" | "accessible";
export type CameraMode = "overview" | "front" | "seat" | "free" | "screen_view";
export type GraphicsQuality = "low" | "medium" | "high";

export interface SeatRecord {
  seatId: string;       // DB show_seat or seat UUID
  seatCode: string;     // e.g. "D5"
  meshName: string;     // e.g. "Seat_D5" matching Blender GLB node
  rowLabel: string;
  seatNumber: number;
  category: SeatCategory;
  pricePaise: number;
  status: SeatStatus;
  heldByCurrentUser?: boolean;
  isAccessible?: boolean;
}

export interface LoadCinemaPayload {
  modelUrl?: string;
  hallName?: string;
  movieTitle?: string;
  trailerUrl?: string;
  trailerAspectRatio?: number;
  maxTickets?: number;
  seats?: SeatRecord[];
  selectedSeatIds?: string[];
  quality?: GraphicsQuality;
}

export interface FlutterIncomingMessage {
  type:
    | "loadCinema"
    | "updateSeatStates"
    | "focusSeat"
    | "playTrailer"
    | "pauseTrailer"
    | "setMuted"
    | "setScreenBrightness"
    | "setCameraMode"
    | "clearSelection"
    | "toggleSeat"
    | "setGraphicsQuality"
    | "recommendBestSeats"
    | "captureSnapshot";
  payload?: unknown;
}

export interface BridgeOutgoingEvent {
  event:
    | "onSceneReady"
    | "onSeatSelected"
    | "onSeatDeselected"
    | "onSeatInspection"
    | "onTrailerError"
    | "onTrailerState"
    | "onCameraModeChanged"
    | "onSelectionRejected"
    | "onBestSeatsRecommended"
    | "onSnapshotReady"
    | "onError";
  data?: unknown;
}
