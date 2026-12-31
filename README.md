<p align="center">
  <img src="docs/screenshots/lumiere_logo.jpg" width="110" alt="Lumiere 3D Cinema Logo" />
</p>

# 🎬 Lumiere — Immersive 3D Cinema Ticket Booking Platform

A full-stack luxury movie ticket booking platform that lets customers **step inside a photorealistic 3D cinema auditorium before booking seats**, watch live movie trailers/teasers projected directly onto the giant CinemaScope screen, inspect eye-level sightlines from any chair, lock seats atomically in real time, and confirm bookings with digital QR tickets.

![Lumiere 3D Cinema Auditorium — Hero Overview](docs/screenshots/blender_hero_overview.png)

---

## 📸 3D Auditorium Gallery (Blender 5.3 — 1920×1080 Eevee)

| Front Center View (CinemaScope 2.39:1 Screen) | Reverse View (Risers, LEDs & Projection Booth) |
| :---: | :---: |
| ![Screen Front View](docs/screenshots/blender_screen_front.png) | ![Reverse Auditorium View](docs/screenshots/blender_reverse_auditorium.png) |

| VIP Tier Seats (Brass Trim & Cupholders) | Row G Luxury Club Recliners |
| :---: | :---: |
| ![VIP Close-up](docs/screenshots/blender_vip_closeup.png) | ![Luxury Recliners Close-up](docs/screenshots/blender_recliners_closeup.png) |

---

## ✨ Key Features

### 🎭 3D Cinema Auditorium (Blender + Three.js)
- **Architectural-grade luxury auditorium** built in Blender 5.3 with fluted walnut acoustic slat bays, brushed brass pilasters, warm sconces, pleated velvet stage curtains, coffered ceiling with Dolby Atmos pods, circular brass projector lenses, glowing emerald `EXIT` signs, and Art-Deco burgundy carpet.
- **120 FPS target & mobile WebGL optimization:**
  - All 68 seats upgraded to **smooth sculpted plush luxury sofas** (deep rounded cushions, lumbar bolsters, full upholstered armrests, brass cupholders, and Director's Cut club sofa recliners with extended footrests in Row G).
  - **Glowing Row Letters (`A`–`G`) & Seat Number Plaques (`A1`–`G8`)** baked into a single shared texture atlas (`seat_row_atlas.png`) with backface culling enabled (`use_backface_culling = True` / `THREE.FrontSide`) so labels read crisply from both front and rear views with zero mirroring.
  - Static architecture merged into batched meshes (**225 → 119 meshes**), procedural 8-octave walnut noise replaced by a fast packed `512×512` wood grain PNG (`walnut_grain.png`), **single fast shadow caster**, `taa_samples = 4`, `shadow_resolution_scale = 0.5`, and **`use_taa_reprojection = False`** for fluid 120 FPS viewport orbiting and zero resolution shifts.
  - Live **FPS meter & graphics tier selector (`Eco / Balanced / Ultra`)** built right into `cinema-3d/`.
- **Live `VideoTexture` cinema screen:** Plays real `.mp4`/`.webm`/`.mov` trailers or admin-uploaded teaser clips directly on `Cinema_Screen` with exact aspect-ratio preservation, timeline seek bar, play/pause, mute/unmute, brightness control, and **real-time dynamic screen bounce lighting** illuminating the walls and seats.
- **5 wall-clamped camera modes:** `Overview`, `Front`, `Explore`, `Seat Inspection`, and eye-level **`View From Seat`** looking straight at the screen.

### 🎟️ Realistic BookMyShow / District-Style Seat Booking
- Interactive raycast selection across **68 individually mapped seats** (`Regular`, `Accessible`, `Premium`, `VIP`, `Luxury Recliner`).
- **Clear semantic states:** `Available` (Green), `Selected` (Blue + subtle pulse), `Held` (Amber with live `05:00` countdown), `Booked` (Red), `Unavailable` (Grey).
- **Showtime switching** (`04:15 PM`, `07:30 PM`, `10:45 PM`) with independent per-show seat inventory.
- **Smart "Best Seats" recommendation**, ticket count selector (`Max: 2 / 4 / 6 / 10`), removable seat chips, and live itemized fare breakdown (base price + convenience fee `₹35/seat` + `GST 18% on fee`).
- **Atomic seat locking & real-time sync:**
  - **Production:** Supabase PostgreSQL `FOR UPDATE` RPC (`hold_seats_for_booking`) + Supabase Realtime (`show_seats`).
  - **Local dev out-of-the-box:** Built-in Server-Sent Events (`/api/events`) + `BroadcastChannel` so opening two browser tabs updates held/booked seats instantaneously!

### 📡 Admin Teaser / Video Clip Upload → Live 3D Screen Broadcast
- Upload any **`.mp4` / `.webm` / `.mov` clip** (or paste an authorized direct MP4 URL) from `admin-dashboard/` or directly via the **`↑ Upload Video`** button in `cinema-3d/`.
- Streams to **Supabase Storage** when configured, or directly to `cinema-3d/public/videos/` via `/api/upload-trailer` in local dev.
- Immediately broadcasts over **SSE / Realtime** so every connected 3D cinema viewer swaps the live screen video instantaneously.
- Includes a **Live 3D Auditorium Monitor** tab inside the Admin Dashboard.

### 📱 Flutter Mobile Application (`mobile/`)
- Clean Architecture, feature-first layout with **Riverpod**, **GoRouter**, **Dio**, **Supabase Flutter**, **WebView JavaScript Bridge**, **`shared_preferences`**, and **`qr_flutter`**.
- **Bespoke Lumiere emblem logo**, 3-slide **Onboarding intro**, **Email/Phone/Guest Login**, **Location-Based Theaters** (Hyderabad, Mumbai, Bengaluru, Delhi NCR, Chennai, Visakhapatnam, Kolkata), and **Settings & Profile** (edit session, theme toggle, city picker, 3D quality tier, alerts, cache reset).
- **Full Dark & Light Mode support** (`AppTheme.dark()` obsidian/burgundy/gold & `AppTheme.light()` warm ivory/pearl/burgundy) persisted across restarts.
- **Floating Foggy/Smoky Pill Navigation Bar** (`FoggyPillNavBar`) with frosted `BackdropFilter` blur and soft rising mist gradient veil.
- **Latest December 2026 theatrical lineup** (`Avengers: Doomsday`, `Dune: Part Three`, `King`, `Vrushakarma`, `Eetha`, `Maatrubhumi: May War Rest in Peace`, `Irandu Vaanam`, `Jumanji: Open World`).
- Tapping **`BOOK TICKETS IN 3D HALL`** jumps **directly into the interactive 3D Blender cinema auditorium** with live showtime selection, seat holds, fare summary, and scannable QR tickets.

### 🛡️ Backend & Payments (`backend/`)
- **14 PostgreSQL tables** with strict Row Level Security (RLS) and triggers (`provision_show_seats`, `handle_new_auth_user`).
- **Atomic server-side RPCs:** `hold_seats_for_booking`, `confirm_booking_after_payment` (service-role only, idempotent), `release_expired_holds`, `release_user_hold`.
- **Supabase Edge Functions:** `create-razorpay-order`, `verify-razorpay-payment` (HMAC-SHA256 verification + signed QR payload generation), `release-expired-holds`.

---

## 🗂️ Seat Map Layout (Matches Blender GLB ↔ PostgreSQL 1:1)

| Row | Seats | Category | Base Price | Riser Height (`gltf.y`) | Depth (`gltf.z`) |
| :---: | :---: | :---: | :---: | :---: | :---: |
| **A** | `A1`–`A10` (`A1`, `A10` Accessible) | Regular / Accessible | ₹320 | `0.00m` | `-3.80m` |
| **B** | `B1`–`B10` | Regular | ₹350 | `0.24m` | `-2.40m` |
| **C** | `C1`–`C10` | Premium | ₹480 | `0.50m` | `-1.00m` |
| **D** | `D1`–`D10` | Premium | ₹520 | `0.78m` | `+0.40m` |
| **E** | `E1`–`E10` | VIP | ₹720 | `1.08m` | `+1.80m` |
| **F** | `F1`–`F10` | VIP | ₹780 | `1.40m` | `+3.30m` |
| **G** | `G1`–`G8` (wide club recliners) | Luxury Recliner | ₹1,150 | `1.76m` | `+5.10m` |

---

## 🏗️ Tech Stack & Repository Structure

| Layer | Stack | Path |
| :--- | :--- | :--- |
| **3D Assets** | Blender 5.3, glTF 2.0 (`.glb`), packed PBR PNGs | [`blender/`](blender/) |
| **3D Web Viewer** | Three.js, TypeScript, Vite, SSE/BroadcastChannel, Vercel | [`cinema-3d/`](cinema-3d/) |
| **Mobile App** | Flutter, Dart, Riverpod, GoRouter, Dio, `webview_flutter`, `qr_flutter` | [`mobile/`](mobile/) |
| **Admin Console** | React, TypeScript, Vite, Lucide Icons, Supabase JS | [`admin-dashboard/`](admin-dashboard/) |
| **Backend** | Supabase (PostgreSQL, Auth, Realtime, Storage, Edge Functions), Razorpay | [`backend/`](backend/) |
| **Documentation** | Architecture spec, Blender asset spec, 1080p renders | [`docs/`](docs/) |

```text
lumiere-3d-cinema/
├── blender/
│   ├── source/lumiere_auditorium.blend     # Optimized Blender 5.3 source (1920x1080, Material Preview)
│   ├── exports/lumiere_auditorium.glb      # Exported GLB (117 meshes, 68 seats, ~585 KB)
│   ├── materials/                          # Packed textures (EXIT sign, carpet, screen, walnut grain)
│   └── documentation/ASSET_SPEC.md         # Coordinate & material contract
├── cinema-3d/
│   ├── public/models/lumiere_auditorium.glb
│   ├── src/
│   │   ├── bridge/FlutterBridge.ts         # Bidirectional Flutter ↔ Three.js JSON channel
│   │   ├── camera/CameraController.ts      # 5 damped, wall-clamped camera modes
│   │   ├── materials/SeatMaterials.ts      # Per-seat semantic PBR material states
│   │   ├── performance/QualityManager.ts   # Low / Medium / High graphics tiers
│   │   ├── scene/CinemaScene.ts            # Main renderer, PMREM lighting, raycasting
│   │   ├── seats/SeatManager.ts            # Seat state, hover/select animations, best seats
│   │   ├── sync/RealtimeClient.ts          # SSE + BroadcastChannel real-time client
│   │   └── trailer/TrailerPlayer.ts        # VideoTexture + aspect preserve + dynamic bounce light
│   ├── vercel.json
│   └── vite.config.ts                      # Includes dev upload & SSE real-time middleware
├── mobile/                                 # Flutter Android & Web app
├── admin-dashboard/                        # React operations & live video upload console
├── backend/
│   ├── migrations/0001_initial_schema.sql
│   ├── migrations/0002_rls_and_rpcs.sql
│   ├── functions/                          # Razorpay order/verify + expired hold cleanup
│   ├── seed/0001_seed_sample_data.sql
│   └── .env.example
└── docs/
    ├── ARCHITECTURE.md
    └── screenshots/                        # 1920×1080 Blender Eevee renders
```

---

## 🚀 Quick Start (Local Real-Time Testing)

### 1. Start the 3D Cinema Viewer (`http://localhost:5173`)
```powershell
cd cinema-3d
npm install
npm run dev
```

### 2. Start the Admin Dashboard (`http://localhost:5174`)
```powershell
cd admin-dashboard
npm install
npm run dev
```

**Try both features live right away:**
1. Open `http://localhost:5173` in **two browser tabs** → click seats, switch showtimes, lock tickets (`Amber`), and confirm bookings (`Red`). Updates sync across both tabs instantaneously!
2. Open `http://localhost:5174` → upload any `.mp4` / `.webm` teaser clip → watch it play **immediately on the actual 3D cinema screen** across all open viewers.

### 3. Opening the Blender Auditorium Smoothly
Open `blender/source/lumiere_auditorium.blend` in **Blender 5.3+**:
- It opens directly **inside the theater** at locked `1920×1080 @ 100%` in fluid **Material Preview** mode with scene lights enabled.
- Press **`Numpad 0`** to snap back into the hero camera view.
- Press **`Shift + ~`** (backtick) + `WASD` to walk smoothly down the aisles.
- Press **`F12`** to render a sharp `1920×1080` Eevee still frame.

### 4. Production Backend Setup (Supabase + Razorpay)
1. Create a Supabase project and run SQL files in order:
   - `backend/migrations/0001_initial_schema.sql`
   - `backend/migrations/0002_rls_and_rpcs.sql`
   - `backend/seed/0001_seed_sample_data.sql`
2. Create a public Storage bucket named `movie-trailers` for admin video uploads.
3. Configure Edge Function secrets (see `backend/.env.example`):
   - `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `TICKET_QR_SIGNING_SECRET`, `CRON_SECRET`
4. Deploy Edge Functions:
   - `create-razorpay-order`
   - `verify-razorpay-payment`
   - `release-expired-holds` (schedule every 60s via cron)

### 5. Run the Flutter Mobile App
```powershell
cd mobile
flutter pub get
flutter analyze

flutter run `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY `
  --dart-define=CINEMA_3D_URL=http://10.0.2.2:5173
```

---

## 🔒 Security Best Practices
- Never commit `.env` files, API keys, service-role keys, or Razorpay secrets (enforced via `.gitignore`).
- Razorpay order creation, HMAC-SHA256 signature verification, seat pricing, tax math, and QR ticket signing execute strictly on the server.
- Replace sample open-movie MP4 URLs (Blender Foundation streams) with your licensed trailer CDN URLs before commercial launch.

---

## 📚 Additional Documentation
- [System Architecture & Flutter ↔ Three.js Bridge Spec](docs/ARCHITECTURE.md)
- [Blender Asset & Coordinate Specification](blender/documentation/ASSET_SPEC.md)

---

## ✅ Verified Builds
- **Blender (`lumiere_auditorium.blend` & `.glb`):** Optimized (`225 → 117 meshes`, 68 selectable seats preserved, packed 512px textures, locked `1920×1080@100%`, fluid Material Preview), all 5 angles visually verified.
- **`cinema-3d` (`tsc --noEmit && vite build`):** Passes with 0 errors.
- **`admin-dashboard` (`tsc --noEmit && vite build`):** Passes with 0 errors.
- **`mobile` (`flutter analyze --no-fatal-infos`):** Passes with 0 errors and 0 warnings (`flutter test` requires allowing `flutter_tester.exe` in Windows Smart App Control on this machine).
