-- =============================================================================
-- Lumiere Cinema Platform — Initial Schema Migration (0001_initial_schema.sql)
-- PostgreSQL (Supabase) source of truth for cinemas, 3D seats, shows & bookings
-- =============================================================================

create extension if not exists "pgcrypto";

-- -----------------------------------------------------------------------------
-- ENUMS
-- -----------------------------------------------------------------------------
do $$ begin
  create type public.user_role as enum ('customer', 'staff', 'admin');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.seat_category as enum ('regular', 'premium', 'vip', 'recliner', 'accessible');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.seat_status as enum ('available', 'held', 'booked', 'unavailable');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.booking_status as enum ('pending_payment', 'confirmed', 'cancelled', 'expired', 'failed');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.payment_status as enum ('created', 'authorized', 'captured', 'failed', 'refunded');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.auditorium_type as enum ('standard', 'premium', 'imax', 'recliner', 'luxury');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.movie_status as enum ('now_showing', 'upcoming', 'archived');
exception when duplicate_object then null; end $$;

-- -----------------------------------------------------------------------------
-- HELPERS
-- -----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 1. USERS (profile extending auth.users)
-- -----------------------------------------------------------------------------
create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  email text unique,
  phone text,
  full_name text,
  avatar_url text,
  preferred_city text default 'Mumbai',
  role public.user_role not null default 'customer',
  fcm_token text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_users_updated_at
  before update on public.users
  for each row execute function public.set_updated_at();

-- Automatically provision profile row when a Supabase Auth user signs up
create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.users (id, email, phone, full_name)
  values (
    new.id,
    new.email,
    new.phone,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(coalesce(new.email, 'Guest'), '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- -----------------------------------------------------------------------------
-- 2. MOVIES & TRAILERS
-- -----------------------------------------------------------------------------
create table if not exists public.movies (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  synopsis text not null,
  poster_url text,
  backdrop_url text,
  director text,
  cast_members jsonb not null default '[]'::jsonb,
  genres text[] not null default '{}',
  languages text[] not null default '{}',
  formats text[] not null default '{2D}',
  duration_minutes int not null check (duration_minutes > 0),
  rating numeric(3,1) check (rating between 0 and 10),
  certification text not null default 'UA',
  release_date date not null,
  status public.movie_status not null default 'now_showing',
  is_featured boolean not null default false,
  is_trending boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_movies_status_release on public.movies(status, release_date desc);
create index if not exists idx_movies_genres on public.movies using gin(genres);
create index if not exists idx_movies_languages on public.movies using gin(languages);

create trigger trg_movies_updated_at
  before update on public.movies
  for each row execute function public.set_updated_at();

create table if not exists public.movie_trailers (
  id uuid primary key default gen_random_uuid(),
  movie_id uuid not null references public.movies(id) on delete cascade,
  title text not null,
  video_url text not null,
  mime_type text not null default 'video/mp4',
  aspect_ratio numeric(6,4) not null default 1.7778,
  thumbnail_url text,
  language text not null default 'English',
  is_primary boolean not null default false,
  is_authorized boolean not null default true,
  duration_seconds int,
  created_at timestamptz not null default now()
);

create index if not exists idx_movie_trailers_movie on public.movie_trailers(movie_id);

-- -----------------------------------------------------------------------------
-- 3. CINEMAS, AUDITORIUMS (HALLS), AND PHYSICAL SEATS
-- -----------------------------------------------------------------------------
create table if not exists public.cinemas (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  city text not null,
  address text not null,
  latitude numeric(9,6),
  longitude numeric(9,6),
  amenities text[] not null default '{}',
  image_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_cinemas_city on public.cinemas(city) where is_active = true;

create trigger trg_cinemas_updated_at
  before update on public.cinemas
  for each row execute function public.set_updated_at();

create table if not exists public.cinema_halls (
  id uuid primary key default gen_random_uuid(),
  cinema_id uuid not null references public.cinemas(id) on delete cascade,
  name text not null,
  auditorium_type public.auditorium_type not null default 'premium',
  total_seats int not null default 0,
  total_rows int not null default 0,
  screen_aspect_ratio numeric(6,4) not null default 2.3900,
  screen_mesh_name text not null default 'Cinema_Screen',
  model_glb_url text,
  model_version text not null default '1.0.0',
  layout_config jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (cinema_id, name)
);

create trigger trg_cinema_halls_updated_at
  before update on public.cinema_halls
  for each row execute function public.set_updated_at();

create table if not exists public.seats (
  id uuid primary key default gen_random_uuid(),
  hall_id uuid not null references public.cinema_halls(id) on delete cascade,
  seat_code text not null,          -- e.g. 'A1', 'D5'
  mesh_name text not null,          -- e.g. 'Seat_A1' matching Blender GLB node
  row_label text not null,          -- e.g. 'A'
  row_index int not null,           -- 0 = front closest to screen
  seat_number int not null,         -- 1..N left to right
  category public.seat_category not null default 'regular',
  base_price_paise int not null check (base_price_paise >= 0),
  pos_x numeric(8,4) not null,
  pos_y numeric(8,4) not null,
  pos_z numeric(8,4) not null,
  look_at_x numeric(8,4) not null default 0,
  look_at_y numeric(8,4) not null default 2.8,
  look_at_z numeric(8,4) not null default -8.0,
  is_accessible boolean not null default false,
  is_active boolean not null default true,
  unique (hall_id, seat_code),
  unique (hall_id, mesh_name)
);

create index if not exists idx_seats_hall on public.seats(hall_id, row_index, seat_number);

-- -----------------------------------------------------------------------------
-- 4. SHOWS & PER-SHOW SEAT INVENTORY
-- -----------------------------------------------------------------------------
create table if not exists public.shows (
  id uuid primary key default gen_random_uuid(),
  movie_id uuid not null references public.movies(id) on delete restrict,
  hall_id uuid not null references public.cinema_halls(id) on delete restrict,
  language text not null,
  format text not null default '2D',
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  price_overrides jsonb not null default '{}'::jsonb, -- {"vip": 95000, "recliner": 120000}
  convenience_fee_paise int not null default 3500,
  tax_rate_percent numeric(5,2) not null default 18.00,
  hold_duration_seconds int not null default 300 check (hold_duration_seconds between 60 and 900),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);

create index if not exists idx_shows_movie_time on public.shows(movie_id, starts_at) where is_active = true;
create index if not exists idx_shows_hall_time on public.shows(hall_id, starts_at);

create trigger trg_shows_updated_at
  before update on public.shows
  for each row execute function public.set_updated_at();

create table if not exists public.show_seats (
  id uuid primary key default gen_random_uuid(),
  show_id uuid not null references public.shows(id) on delete cascade,
  seat_id uuid not null references public.seats(id) on delete restrict,
  status public.seat_status not null default 'available',
  price_paise int not null check (price_paise >= 0),
  held_by uuid references public.users(id) on delete set null,
  held_until timestamptz,
  booking_id uuid,
  version int not null default 1,
  updated_at timestamptz not null default now(),
  unique (show_id, seat_id)
);

create index if not exists idx_show_seats_show_status on public.show_seats(show_id, status);
create index if not exists idx_show_seats_held_expiry on public.show_seats(held_until) where status = 'held';

create trigger trg_show_seats_updated_at
  before update on public.show_seats
  for each row execute function public.set_updated_at();

-- Auto-populate show_seats when a new show is inserted
create or replace function public.provision_show_seats()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.show_seats (show_id, seat_id, status, price_paise)
  select
    new.id,
    s.id,
    case when s.is_active then 'available'::public.seat_status else 'unavailable'::public.seat_status end,
    coalesce(
      (new.price_overrides ->> s.category::text)::int,
      s.base_price_paise
    )
  from public.seats s
  where s.hall_id = new.hall_id
  on conflict (show_id, seat_id) do nothing;
  return new;
end;
$$;

drop trigger if exists trg_provision_show_seats on public.shows;
create trigger trg_provision_show_seats
  after insert on public.shows
  for each row execute function public.provision_show_seats();

-- -----------------------------------------------------------------------------
-- 5. BOOKINGS, BOOKING SEATS, PAYMENTS, TICKETS, NOTIFICATIONS
-- -----------------------------------------------------------------------------
create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  booking_code text not null unique default ('LUM-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),
  user_id uuid not null references public.users(id) on delete restrict,
  show_id uuid not null references public.shows(id) on delete restrict,
  status public.booking_status not null default 'pending_payment',
  subtotal_paise int not null check (subtotal_paise >= 0),
  convenience_fee_paise int not null check (convenience_fee_paise >= 0),
  tax_paise int not null check (tax_paise >= 0),
  total_paise int not null check (total_paise >= 0),
  currency text not null default 'INR',
  expires_at timestamptz not null,
  confirmed_at timestamptz,
  cancelled_at timestamptz,
  cancellation_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_bookings_user on public.bookings(user_id, created_at desc);
create index if not exists idx_bookings_status_expiry on public.bookings(status, expires_at) where status = 'pending_payment';

create trigger trg_bookings_updated_at
  before update on public.bookings
  for each row execute function public.set_updated_at();

alter table public.show_seats
  add constraint fk_show_seats_booking
  foreign key (booking_id) references public.bookings(id) on delete set null;

create table if not exists public.booking_seats (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  show_seat_id uuid not null references public.show_seats(id) on delete restrict,
  seat_code text not null,
  category public.seat_category not null,
  price_paise int not null check (price_paise >= 0),
  unique (booking_id, show_seat_id)
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  user_id uuid not null references public.users(id) on delete restrict,
  provider text not null default 'razorpay',
  provider_order_id text unique,
  provider_payment_id text unique,
  provider_signature text,
  amount_paise int not null check (amount_paise >= 0),
  currency text not null default 'INR',
  status public.payment_status not null default 'created',
  raw_webhook jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_payments_booking on public.payments(booking_id);

create trigger trg_payments_updated_at
  before update on public.payments
  for each row execute function public.set_updated_at();

create table if not exists public.tickets (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete restrict,
  user_id uuid not null references public.users(id) on delete restrict,
  qr_payload text not null,
  qr_signature text not null,
  is_validated boolean not null default false,
  validated_at timestamptz,
  issued_at timestamptz not null default now()
);

create index if not exists idx_tickets_user on public.tickets(user_id, issued_at desc);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  title text not null,
  body text not null,
  channel text not null default 'push', -- push | email | in_app
  metadata jsonb not null default '{}'::jsonb,
  is_read boolean not null default false,
  sent_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user on public.notifications(user_id, created_at desc);

-- -----------------------------------------------------------------------------
-- 6. SPECIAL OFFERS (for Home screen)
-- -----------------------------------------------------------------------------
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  title text not null,
  description text not null,
  discount_percent numeric(5,2),
  max_discount_paise int,
  valid_until timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- Enable Supabase Realtime replication for live seat updates
do $$ begin
  alter publication supabase_realtime add table public.show_seats;
exception when duplicate_object then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.bookings;
exception when duplicate_object then null; end $$;
