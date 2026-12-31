# Lumiere Auditorium — Blender Asset Specification

## Source & Export Files
- **Source `.blend`**: `blender/source/lumiere_auditorium.blend`
- **Exported GLB (pipeline)**: `blender/exports/lumiere_auditorium.glb`
- **Runtime GLB (Three.js)**: `cinema-3d/public/models/lumiere_auditorium.glb`
- **Meshes exported**: 225 (68 individually selectable seats + architecture, lighting fixtures, stage & screen)
- **File size**: ~342 KB

## Coordinate Convention
Blender uses Z-up; glTF exports with `export_yup=True`, mapping:
- `gltf.x = blender.x`
- `gltf.y = blender.z`
- `gltf.z = -blender.y`

## Screen Mesh Contract
- **Node Name**: `Cinema_Screen`
- **Dimensions**: `10.40m × 4.35m` (2.39:1 CinemaScope)
- **Center (glTF Y-up)**: `(0.0, 3.35, -8.90)`
- **UVs**: Planar `[0..1, 0..1]` facing audience (`+Z` in Three.js)
- Three.js binds a `THREE.VideoTexture` (`flipY = false`) with exact aspect-ratio preservation to `Cinema_Screen`.

## Physical Seat Mapping (`Seat_A1` .. `Seat_G8`)
Every seat node matches PostgreSQL `public.seats.mesh_name`:

| Row | Seats | Category | Riser Elevation (`gltf.y`) | Depth (`gltf.z`) |
| --- | --- | --- | --- | --- |
| A | A1–A10 (`A1`, `A10` accessible) | `regular` / `accessible` | `0.00m` | `-3.80m` |
| B | B1–B10 | `regular` | `0.24m` | `-2.40m` |
| C | C1–C10 | `premium` | `0.50m` | `-1.00m` |
| D | D1–D10 | `premium` | `0.78m` | `+0.40m` |
| E | E1–E10 | `vip` | `1.08m` | `+1.80m` |
| F | F1–F10 | `vip` | `1.40m` | `+3.30m` |
| G | G1–G8 (club recliners) | `recliner` | `1.76m` | `+5.10m` |

## Material Slots per Seat
1. Slot 0 (`Mat_Seat_*`): Cloned per seat in Three.js for independent availability/selection/hover coloring.
2. Slot 1 (`Mat_Anodized_Black`): Shared stanchions, armrests & cupholders.
3. Slot 2 (`Mat_Brushed_Brass`): Shared brass trim accents (VIP, Premium, Recliner).
