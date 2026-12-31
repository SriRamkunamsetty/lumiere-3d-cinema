# Lumiere — Immersive 3D Cinema Booking Platform

A full-stack luxury movie ticket booking platform featuring a **real Blender-modeled 3D cinema auditorium**, **Three.js real-time WebGL rendering with live trailer `VideoTexture` projection**, **bidirectional Flutter WebView bridge**, **Supabase PostgreSQL + Realtime atomic seat locking**, **Razorpay server-side HMAC payment verification**, **digital QR tickets**, and an **operations admin dashboard**.

## Repository Structure

```text
3d movie ticket booking/
├── blender/
│   ├── source/lumiere_auditorium.blend     # Live Blender 5.3 source scene
│   ├── exports/lumiere_auditorium.glb      # Exported GLB (225 meshes, 68 seats, ~342 KB)
│   └── documentation/ASSET_SPEC.md         # Seat coordinates & material contracts
├── cinema-3d/                              # Three.js + Vite + TypeScript WebGL viewer (Vercel)
├── mobile/                                 # Flutter Android & Web app (Clean Architecture + Riverpod)
├── backend/
│   ├── migrations/0001_initial_schema.sql  # 14 tables + triggers + Realtime publication
│   ├── migrations/0002_rls_and_rpcs.sql    # RLS + atomic FOR UPDATE seat holds
│   ├── functions/                          # Razorpay order/verify + expired-hold cleanup
│   └── seed/0001_seed_sample_data.sql      # Sample catalog + exact 68-seat coordinate seed
├── admin-dashboard/                        # React + Vite + TypeScript Supabase admin console
└── docs/ARCHITECTURE.md                    # System architecture & JS bridge spec
```

## Quick Start

### 1. 3D Cinema Auditorium Viewer (`cinema-3d/`)
```powershell
cd cinema-3d
npm install
npm run dev      # Opens http://localhost:5173 with Blender auditorium + live sample trailer
npm run build    # Type-checks & builds production bundle for Vercel
```

### 2. Supabase Backend (`backend/`)
1. Create a Supabase project and run:
   - `backend/migrations/0001_initial_schema.sql`
   - `backend/migrations/0002_rls_and_rpcs.sql`
   - `backend/seed/0001_seed_sample_data.sql`
2. Configure Edge Function secrets from `backend/.env.example`:
   - `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `TICKET_QR_SIGNING_SECRET`, `CRON_SECRET`
3. Deploy Edge Functions:
   - `create-razorpay-order`
   - `verify-razorpay-payment`
   - `release-expired-holds` (schedule every 60s via cron)

### 3. Flutter Mobile App (`mobile/`)
```powershell
cd mobile
flutter pub get
flutter analyze
flutter test

# Run against live backend & hosted/local Three.js viewer:
flutter run `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY `
  --dart-define=CINEMA_3D_URL=http://10.0.2.2:5173
```

### 4. Admin Dashboard (`admin-dashboard/`)
```powershell
cd admin-dashboard
npm install
# Create .env with VITE_SUPABASE_URL & VITE_SUPABASE_ANON_KEY
npm run dev      # Opens http://localhost:5174
npm run build
```

## Verified Status & External Credentials Required
- **Blender asset**: Built, visually inspected in Eevee hero + reverse renders, saved as `.blend`, and exported as optimized `.glb` (`342.2 KB`).
- **Three.js viewer (`cinema-3d/`)**: Built with `tsc --noEmit && vite build`.
- **External services requiring user keys**: Supabase project URL/anon key, Razorpay test/live credentials, and authorized production movie trailer CDN URLs (sample streams use CORS-friendly Blender Foundation open movie MP4s).
