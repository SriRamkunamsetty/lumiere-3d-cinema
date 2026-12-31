-- =============================================================================
-- Lumiere Cinema Platform — Row Level Security & Atomic RPCs (0002_rls_and_rpcs.sql)
-- =============================================================================

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.users
    where id = auth.uid() and role = 'admin'
  );
$$;

-- Enable RLS on every table
alter table public.users enable row level security;
alter table public.movies enable row level security;
alter table public.movie_trailers enable row level security;
alter table public.cinemas enable row level security;
alter table public.cinema_halls enable row level security;
alter table public.seats enable row level security;
alter table public.shows enable row level security;
alter table public.show_seats enable row level security;
alter table public.bookings enable row level security;
alter table public.booking_seats enable row level security;
alter table public.payments enable row level security;
alter table public.tickets enable row level security;
alter table public.notifications enable row level security;
alter table public.offers enable row level security;

-- USERS
create policy users_select_self_or_admin on public.users
  for select using (id = auth.uid() or public.is_admin());
create policy users_update_self on public.users
  for update using (id = auth.uid())
  with check (id = auth.uid() and role = (select role from public.users where id = auth.uid()));

-- PUBLIC CATALOG READ / ADMIN WRITE
create policy movies_public_read on public.movies for select using (true);
create policy movies_admin_write on public.movies for all using (public.is_admin()) with check (public.is_admin());

create policy trailers_public_read on public.movie_trailers for select using (is_authorized = true or public.is_admin());
create policy trailers_admin_write on public.movie_trailers for all using (public.is_admin()) with check (public.is_admin());

create policy cinemas_public_read on public.cinemas for select using (is_active = true or public.is_admin());
create policy cinemas_admin_write on public.cinemas for all using (public.is_admin()) with check (public.is_admin());

create policy halls_public_read on public.cinema_halls for select using (true);
create policy halls_admin_write on public.cinema_halls for all using (public.is_admin()) with check (public.is_admin());

create policy seats_public_read on public.seats for select using (true);
create policy seats_admin_write on public.seats for all using (public.is_admin()) with check (public.is_admin());

create policy shows_public_read on public.shows for select using (is_active = true or public.is_admin());
create policy shows_admin_write on public.shows for all using (public.is_admin()) with check (public.is_admin());

create policy show_seats_public_read on public.show_seats for select using (true);
create policy show_seats_admin_write on public.show_seats for all using (public.is_admin()) with check (public.is_admin());

create policy offers_public_read on public.offers for select using (is_active = true or public.is_admin());
create policy offers_admin_write on public.offers for all using (public.is_admin()) with check (public.is_admin());

-- PRIVATE USER RECORDS (mutations happen via SECURITY DEFINER RPCs / Edge Functions)
create policy bookings_select_owner_or_admin on public.bookings
  for select using (user_id = auth.uid() or public.is_admin());

create policy booking_seats_select_owner_or_admin on public.booking_seats
  for select using (
    exists (
      select 1 from public.bookings b
      where b.id = booking_seats.booking_id
        and (b.user_id = auth.uid() or public.is_admin())
    )
  );

create policy payments_select_owner_or_admin on public.payments
  for select using (user_id = auth.uid() or public.is_admin());

create policy tickets_select_owner_or_admin on public.tickets
  for select using (user_id = auth.uid() or public.is_admin());

create policy notifications_select_owner on public.notifications
  for select using (user_id = auth.uid() or public.is_admin());
create policy notifications_update_owner on public.notifications
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());

-- =============================================================================
-- ATOMIC SEAT RELEASE (call from pg_cron or Edge Function every minute)
-- =============================================================================
create or replace function public.release_expired_holds()
returns int language plpgsql security definer set search_path = public as $$
declare
  released_count int := 0;
begin
  -- Release expired seats
  with expired_seats as (
    update public.show_seats
    set status = 'available',
        held_by = null,
        held_until = null,
        booking_id = null,
        version = version + 1
    where status = 'held'
      and held_until is not null
      and held_until < now()
    returning id
  )
  select count(*) into released_count from expired_seats;

  -- Mark pending bookings whose expiry has passed as expired
  update public.bookings
  set status = 'expired'
  where status = 'pending_payment'
    and expires_at < now();

  return released_count;
end;
$$;

-- =============================================================================
-- ATOMIC SEAT HOLD & PENDING BOOKING CREATION
-- Prevents double-booking via row-level FOR UPDATE locking in sorted order
-- =============================================================================
create or replace function public.hold_seats_for_booking(
  p_show_id uuid,
  p_seat_ids uuid[],
  p_max_tickets int default 10
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_user_id uuid := auth.uid();
  v_show record;
  v_seat_count int;
  v_locked_count int;
  v_unavailable text[];
  v_subtotal int := 0;
  v_convenience int := 0;
  v_tax int := 0;
  v_total int := 0;
  v_expires_at timestamptz;
  v_booking record;
begin
  if v_user_id is null then
    raise exception 'AUTHENTICATION_REQUIRED';
  end if;

  -- First clear any stale holds so legitimately freed seats can be claimed
  perform public.release_expired_holds();

  if p_seat_ids is null or array_length(p_seat_ids, 1) is null then
    raise exception 'NO_SEATS_SELECTED';
  end if;

  -- Deduplicate seat array
  select array_agg(distinct s order by s) into p_seat_ids from unnest(p_seat_ids) as s;
  v_seat_count := array_length(p_seat_ids, 1);

  if v_seat_count > p_max_tickets then
    raise exception 'MAX_TICKET_LIMIT_EXCEEDED';
  end if;

  select * into v_show
  from public.shows
  where id = p_show_id and is_active = true and starts_at > now();

  if not found then
    raise exception 'SHOW_NOT_AVAILABLE';
  end if;

  -- Lock rows in deterministic UUID order to prevent deadlocks
  perform 1
  from public.show_seats ss
  where ss.show_id = p_show_id
    and ss.seat_id = any(p_seat_ids)
  order by ss.seat_id
  for update;

  select count(*) into v_locked_count
  from public.show_seats ss
  where ss.show_id = p_show_id and ss.seat_id = any(p_seat_ids);

  if v_locked_count <> v_seat_count then
    raise exception 'INVALID_SEAT_SELECTION';
  end if;

  -- Check if any seat is not available (and not already held by this same user)
  select array_agg(s.seat_code order by s.seat_code) into v_unavailable
  from public.show_seats ss
  join public.seats s on s.id = ss.seat_id
  where ss.show_id = p_show_id
    and ss.seat_id = any(p_seat_ids)
    and not (
      ss.status = 'available'
      or (ss.status = 'held' and ss.held_by = v_user_id and ss.held_until > now())
    );

  if v_unavailable is not null and array_length(v_unavailable, 1) > 0 then
    return jsonb_build_object(
      'success', false,
      'error', 'SEATS_UNAVAILABLE',
      'unavailable_seats', to_jsonb(v_unavailable)
    );
  end if;

  select coalesce(sum(ss.price_paise), 0) into v_subtotal
  from public.show_seats ss
  where ss.show_id = p_show_id and ss.seat_id = any(p_seat_ids);

  v_convenience := v_show.convenience_fee_paise * v_seat_count;
  v_tax := round((v_convenience * v_show.tax_rate_percent) / 100.0)::int;
  v_total := v_subtotal + v_convenience + v_tax;
  v_expires_at := now() + make_interval(secs => v_show.hold_duration_seconds);

  -- Release any previous active pending booking from this user for the same show
  update public.show_seats
  set status = 'available', held_by = null, held_until = null, booking_id = null, version = version + 1
  where show_id = p_show_id
    and held_by = v_user_id
    and status = 'held'
    and not (seat_id = any(p_seat_ids));

  update public.bookings
  set status = 'expired'
  where user_id = v_user_id
    and show_id = p_show_id
    and status = 'pending_payment';

  insert into public.bookings (
    user_id, show_id, status,
    subtotal_paise, convenience_fee_paise, tax_paise, total_paise,
    expires_at
  ) values (
    v_user_id, p_show_id, 'pending_payment',
    v_subtotal, v_convenience, v_tax, v_total,
    v_expires_at
  )
  returning * into v_booking;

  update public.show_seats
  set status = 'held',
      held_by = v_user_id,
      held_until = v_expires_at,
      booking_id = v_booking.id,
      version = version + 1
  where show_id = p_show_id
    and seat_id = any(p_seat_ids);

  insert into public.booking_seats (booking_id, show_seat_id, seat_code, category, price_paise)
  select v_booking.id, ss.id, s.seat_code, s.category, ss.price_paise
  from public.show_seats ss
  join public.seats s on s.id = ss.seat_id
  where ss.show_id = p_show_id and ss.seat_id = any(p_seat_ids);

  return jsonb_build_object(
    'success', true,
    'booking_id', v_booking.id,
    'booking_code', v_booking.booking_code,
    'expires_at', v_booking.expires_at,
    'subtotal_paise', v_subtotal,
    'convenience_fee_paise', v_convenience,
    'tax_paise', v_tax,
    'total_paise', v_total
  );
end;
$$;

-- =============================================================================
-- SERVER-SIDE CONFIRMATION (SERVICE ROLE ONLY — called after Razorpay HMAC check)
-- Idempotent so duplicate webhooks/callbacks never create duplicate tickets
-- =============================================================================
create or replace function public.confirm_booking_after_payment(
  p_booking_id uuid,
  p_provider_order_id text,
  p_provider_payment_id text,
  p_provider_signature text,
  p_qr_payload text,
  p_qr_signature text
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_booking record;
  v_ticket record;
begin
  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found then
    raise exception 'BOOKING_NOT_FOUND';
  end if;

  -- Idempotency check
  if v_booking.status = 'confirmed' then
    select * into v_ticket from public.tickets where booking_id = p_booking_id;
    return jsonb_build_object(
      'success', true,
      'idempotent', true,
      'booking_id', v_booking.id,
      'booking_code', v_booking.booking_code,
      'ticket_id', v_ticket.id,
      'qr_payload', v_ticket.qr_payload
    );
  end if;

  if v_booking.status <> 'pending_payment' then
    raise exception 'BOOKING_NOT_PAYABLE_%', v_booking.status;
  end if;

  -- Verify seats are still reserved for this booking
  perform 1 from public.show_seats
  where booking_id = p_booking_id
  for update;

  update public.payments
  set provider_payment_id = p_provider_payment_id,
      provider_signature = p_provider_signature,
      status = 'captured'
  where booking_id = p_booking_id
    and provider_order_id = p_provider_order_id;

  update public.show_seats
  set status = 'booked',
      held_until = null,
      version = version + 1
  where booking_id = p_booking_id;

  update public.bookings
  set status = 'confirmed',
      confirmed_at = now()
  where id = p_booking_id;

  insert into public.tickets (booking_id, user_id, qr_payload, qr_signature)
  values (p_booking_id, v_booking.user_id, p_qr_payload, p_qr_signature)
  on conflict (booking_id) do update set issued_at = public.tickets.issued_at
  returning * into v_ticket;

  insert into public.notifications (user_id, title, body, channel, metadata)
  values (
    v_booking.user_id,
    'Booking Confirmed',
    'Your tickets for booking ' || v_booking.booking_code || ' are ready.',
    'push',
    jsonb_build_object('booking_id', v_booking.id, 'booking_code', v_booking.booking_code)
  );

  return jsonb_build_object(
    'success', true,
    'idempotent', false,
    'booking_id', v_booking.id,
    'booking_code', v_booking.booking_code,
    'ticket_id', v_ticket.id,
    'qr_payload', v_ticket.qr_payload
  );
end;
$$;

-- Restrict confirmation RPC strictly to service_role
revoke all on function public.confirm_booking_after_payment(uuid, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.confirm_booking_after_payment(uuid, text, text, text, text, text) to service_role;

-- Allow authenticated users to release their own hold if they cancel/navigate back
create or replace function public.release_user_hold(p_booking_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.show_seats
  set status = 'available', held_by = null, held_until = null, booking_id = null, version = version + 1
  where booking_id = p_booking_id
    and held_by = auth.uid()
    and status = 'held';

  update public.bookings
  set status = 'cancelled', cancelled_at = now(), cancellation_reason = 'User released hold'
  where id = p_booking_id
    and user_id = auth.uid()
    and status = 'pending_payment';

  return found;
end;
$$;

grant execute on function public.hold_seats_for_booking(uuid, uuid[], int) to authenticated;
grant execute on function public.release_user_hold(uuid) to authenticated;
grant execute on function public.release_expired_holds() to service_role;
