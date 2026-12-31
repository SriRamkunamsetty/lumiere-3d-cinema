# Lumiere 3D Cinema Platform — Architecture Overview

## End-to-End System Flow
```text
Flutter Mobile App (Riverpod + GoRouter + WebView)
    ├── Catalog / Showtimes / Auth ──► Supabase PostgreSQL + Auth (RLS)
    ├── Realtime Seat Sync ──────────► Supabase Realtime (`public.show_seats`)
    ├── 3D Auditorium Bridge ────────► Three.js App (Vercel) ◄── lumiere_auditorium.glb (Blender)
    │       ├── VideoTexture ◄──────── Authorized Trailer MP4 Stream
    │       └── Raycaster ───────────► Seat_A1..Seat_G8 ↔ DB show_seats
    ├── Atomic Seat Hold ────────────► RPC `hold_seats_for_booking` (FOR UPDATE)
    ├── Razorpay Checkout ───────────► Edge Fn `create-razorpay-order`
    └── Server Verification + QR ────► Edge Fn `verify-razorpay-payment` → `confirm_booking_after_payment`
```

## Flutter ↔ Three.js JSON Bridge Contract
**Flutter → Three.js (`window.__onFlutterMessage`)**
- `loadCinema`: `{ modelUrl, hallName, movieTitle, trailerUrl, maxTickets, seats[] }`
- `updateSeatStates`: `SeatRecord[]`
- `focusSeat`: `{ meshName, seatId, screenView }`
- `playTrailer` / `pauseTrailer` / `setMuted` / `setScreenBrightness`
- `setCameraMode`: `{ mode: "overview" | "front" | "seat" | "free" | "screen_view" }`
- `clearSelection` / `recommendBestSeats` / `setGraphicsQuality`

**Three.js → Flutter (`CinemaBridge.postMessage`)**
- `onSceneReady`
- `onSeatSelected` / `onSeatDeselected` / `onSelectionRejected`
- `onSeatInspection`
- `onTrailerState` / `onTrailerError`
- `onCameraModeChanged`
- `onBestSeatsRecommended`
- `onError`

## Security & Booking Integrity Guarantees
- **Zero client-side trust**: All seat holds, pricing totals, convenience fees, taxes, and expiry timestamps are computed inside PostgreSQL `SECURITY DEFINER` RPCs with row-level `FOR UPDATE` locks sorted deterministically to prevent deadlocks and double-booking.
- **Idempotent payments**: `confirm_booking_after_payment` is restricted to `service_role` and safely handles duplicate payment callbacks/webhooks without issuing duplicate tickets.
- **No secret keys in client apps**: Razorpay secret key and QR signing secret live exclusively in Supabase Edge Functions environment secrets.
