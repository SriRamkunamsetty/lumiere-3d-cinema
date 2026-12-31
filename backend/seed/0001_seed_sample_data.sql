-- =============================================================================
-- Lumiere Cinema Platform — Sample Seed Data (0001_seed_sample_data.sql)
-- NOTE: Authorized CC0/sample video URLs are configurable via admin dashboard.
-- Seat coordinates match Blender export (gltf Y-up: x, y=height, z=-blender_y)
-- =============================================================================

-- Movies
insert into public.movies (
  id, slug, title, synopsis, poster_url, backdrop_url, director, cast_members,
  genres, languages, formats, duration_minutes, rating, certification, release_date,
  status, is_featured, is_trending
) values
(
  '11111111-1111-4111-8111-000000000001',
  'meridian-echo',
  'Meridian Echo',
  'When an orbital archivist detects a repeating acoustic anomaly beneath the Antarctic ice shelf, she leads a twilight descent into a forgotten meridian station where memory and time bend.',
  'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=800&q=85',
  'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=1600&q=85',
  'Vikramaditya Rao',
  '[{"name":"Ananya Mehta","role":"Dr. Mira Sen"},{"name":"Rohan Kulkarni","role":"Capt. Dev Nair"},{"name":"Claire Beaumont","role":"Director Halstead"}]'::jsonb,
  array['Sci-Fi','Thriller'],
  array['English','Hindi'],
  array['IMAX 3D','Dolby Atmos','2D'],
  148, 8.9, 'UA', '2026-12-18', 'now_showing', true, true
),
(
  '11111111-1111-4111-8111-000000000002',
  'the-velvet-nocturne',
  'The Velvet Nocturne',
  'Inside a crumbling 1950s opera house in Vienna, a blind piano tuner uncovers a midnight rehearsal that links three rival conductors across a single unforgettable night.',
  'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?w=800&q=85',
  'https://images.unsplash.com/photo-1478720568477-152d9b164e26?w=1600&q=85',
  'Elena Lindqvist',
  '[{"name":"Tomasz Novak","role":"Henrik"},{"name":"Meera Krishnan","role":"Sofia"},{"name":"Julian Vance","role":"Maestro Adler"}]'::jsonb,
  array['Drama','Mystery'],
  array['English'],
  array['Dolby Atmos','2D'],
  132, 8.6, 'U', '2026-12-11', 'now_showing', true, false
),
(
  '11111111-1111-4111-8111-000000000003',
  'saffron-horizon',
  'Saffron Horizon',
  'Across the salt flats of Kutch and the high passes of Ladakh, two estranged siblings race the monsoon to return their grandfather''s cinema projector to its village.',
  'https://images.unsplash.com/photo-1440404653325-ab127d49abc1?w=800&q=85',
  'https://images.unsplash.com/photo-1505686994434-e3cc5abf1330?w=1600&q=85',
  'Aarav Deshmukh',
  '[{"name":"Kabir Malhotra","role":"Arjun"},{"name":"Diya Sharma","role":"Naina"}]'::jsonb,
  array['Adventure','Drama'],
  array['Hindi','Tamil','Telugu'],
  array['2D','Dolby Atmos'],
  156, 8.4, 'U', '2026-12-04', 'now_showing', false, true
),
(
  '11111111-1111-4111-8111-000000000004',
  'glass-citadel',
  'Glass Citadel',
  'An architectural whistleblower inside a floating metropolis must hijack its own security blueprints before the solstice audit erases an entire district.',
  'https://images.unsplash.com/photo-1524985069026-dd778a71c7b4?w=800&q=85',
  'https://images.unsplash.com/photo-1595769816263-9b910be24d5f?w=1600&q=85',
  'Marcus Hale',
  '[{"name":"Nadia Okafor","role":"Sloane"},{"name":"Siddharth Iyer","role":"Reza"}]'::jsonb,
  array['Action','Sci-Fi'],
  array['English','Hindi'],
  array['IMAX 3D','2D'],
  141, 8.2, 'UA', '2027-01-15', 'upcoming', true, false
)
on conflict (id) do nothing;

-- Authorized open-source Blender Foundation sample trailers (CORS-friendly mp4 streams; replace with licensed CDN URLs in production)
insert into public.movie_trailers (movie_id, title, video_url, mime_type, aspect_ratio, language, is_primary, is_authorized, duration_seconds)
values
(
  '11111111-1111-4111-8111-000000000001',
  'Official Theatrical Trailer (Sample Stream)',
  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
  'video/mp4', 2.3900, 'English', true, true, 140
),
(
  '11111111-1111-4111-8111-000000000002',
  'Official Trailer (Sample Stream)',
  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
  'video/mp4', 2.3500, 'English', true, true, 130
),
(
  '11111111-1111-4111-8111-000000000003',
  'Official Teaser (Sample Stream)',
  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
  'video/mp4', 1.7778, 'Hindi', true, true, 120
),
(
  '11111111-1111-4111-8111-000000000004',
  'First Look Preview (Sample Stream)',
  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
  'video/mp4', 1.7778, 'English', true, true, 110
);

-- Cinemas
insert into public.cinemas (id, name, city, address, latitude, longitude, amenities)
values
(
  '22222222-2222-4222-8222-000000000001',
  'Lumiere Flagship — Palladium',
  'Mumbai',
  'High Street Palladium, Lower Parel, Mumbai 400013',
  18.9949, 72.8251,
  array['Dolby Atmos','Laser 4K','Valet Parking','Gourmet Lounge','Wheelchair Access']
),
(
  '22222222-2222-4222-8222-000000000002',
  'Lumiere Royale — UB City',
  'Bengaluru',
  'Vittal Mallya Road, UB City, Bengaluru 560001',
  12.9716, 77.5960,
  array['IMAX Laser','Dolby Atmos','Private Suites','Butler Service']
)
on conflict (id) do nothing;

-- Halls
insert into public.cinema_halls (
  id, cinema_id, name, auditorium_type, total_seats, total_rows,
  screen_aspect_ratio, screen_mesh_name, model_glb_url, model_version
) values
(
  '33333333-3333-4333-8333-000000000001',
  '22222222-2222-4222-8222-000000000001',
  'Audi 1 — Grand Premiere',
  'luxury', 68, 7, 2.3900, 'Cinema_Screen', '/models/lumiere_auditorium.glb', '1.0.0'
),
(
  '33333333-3333-4333-8333-000000000002',
  '22222222-2222-4222-8222-000000000002',
  'Audi 2 — Horizon Atmos',
  'premium', 68, 7, 2.3900, 'Cinema_Screen', '/models/lumiere_auditorium.glb', '1.0.0'
)
on conflict (id) do nothing;

-- Generate the 68 physical seats matching Blender geometry exactly (glTF Y-up coordinates)
do $$
declare
  h uuid;
  rows_cfg jsonb := '[
    {"label":"A","idx":0,"z":-3.80,"y":0.00,"cat":"regular","price":32000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"B","idx":1,"z":-2.40,"y":0.24,"cat":"regular","price":35000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"C","idx":2,"z":-1.00,"y":0.50,"cat":"premium","price":48000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"D","idx":3,"z": 0.40,"y":0.78,"cat":"premium","price":52000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"E","idx":4,"z": 1.80,"y":1.08,"cat":"vip","price":72000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"F","idx":5,"z": 3.30,"y":1.40,"cat":"vip","price":78000,"xs":[-4.55,-3.75,-1.95,-1.17,-0.39,0.39,1.17,1.95,3.75,4.55]},
    {"label":"G","idx":6,"z": 5.10,"y":1.76,"cat":"recliner","price":115000,"xs":[-4.55,-3.55,-1.50,-0.50,0.50,1.50,3.55,4.55]}
  ]'::jsonb;
  r jsonb;
  x_val numeric;
  seat_num int;
  s_code text;
begin
  foreach h in array array[
    '33333333-3333-4333-8333-000000000001'::uuid,
    '33333333-3333-4333-8333-000000000002'::uuid
  ] loop
    for r in select * from jsonb_array_elements(rows_cfg) loop
      seat_num := 1;
      for x_val in select value::text::numeric from jsonb_array_elements(r->'xs') loop
        s_code := (r->>'label') || seat_num::text;
        insert into public.seats (
          hall_id, seat_code, mesh_name, row_label, row_index, seat_number,
          category, base_price_paise, pos_x, pos_y, pos_z,
          look_at_x, look_at_y, look_at_z, is_accessible
        ) values (
          h,
          s_code,
          'Seat_' || s_code,
          r->>'label',
          (r->>'idx')::int,
          seat_num,
          case when (r->>'label' = 'A' and (seat_num = 1 or seat_num = 10))
               then 'accessible'::public.seat_category
               else (r->>'cat')::public.seat_category end,
          (r->>'price')::int,
          x_val,
          (r->>'y')::numeric + 0.45,
          (r->>'z')::numeric,
          0.0, 3.35, -8.90,
          (r->>'label' = 'A' and (seat_num = 1 or seat_num = 10))
        ) on conflict (hall_id, seat_code) do nothing;
        seat_num := seat_num + 1;
      end loop;
    end loop;
  end loop;
end $$;

-- Upcoming Shows (trigger auto-provisions show_seats)
insert into public.shows (id, movie_id, hall_id, language, format, starts_at, ends_at)
values
(
  '44444444-4444-4444-8444-000000000001',
  '11111111-1111-4111-8111-000000000001',
  '33333333-3333-4333-8333-000000000001',
  'English', 'IMAX 3D',
  date_trunc('hour', now()) + interval '1 day 18 hours',
  date_trunc('hour', now()) + interval '1 day 20 hours 30 minutes'
),
(
  '44444444-4444-4444-8444-000000000002',
  '11111111-1111-4111-8111-000000000001',
  '33333333-3333-4333-8333-000000000001',
  'English', 'Dolby Atmos',
  date_trunc('hour', now()) + interval '1 day 21 hours 15 minutes',
  date_trunc('hour', now()) + interval '1 day 23 hours 45 minutes'
),
(
  '44444444-4444-4444-8444-000000000003',
  '11111111-1111-4111-8111-000000000002',
  '33333333-3333-4333-8333-000000000001',
  'English', 'Dolby Atmos',
  date_trunc('hour', now()) + interval '2 days 19 hours',
  date_trunc('hour', now()) + interval '2 days 21 hours 15 minutes'
)
on conflict (id) do nothing;

-- Offers
insert into public.offers (code, title, description, discount_percent, max_discount_paise, valid_until)
values
('LUMIERE20', 'Premiere Welcome', '20% off on your first luxury recliner booking.', 20, 40000, now() + interval '90 days'),
('WEEKDAY15', 'Midweek Matinee', 'Flat 15% savings on Tuesday & Wednesday screenings.', 15, 25000, now() + interval '60 days')
on conflict (code) do nothing;
