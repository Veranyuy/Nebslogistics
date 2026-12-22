-- Real courier GPS tracking.
-- The rider console writes the rider's position onto the live order while the
-- delivery is on the way (status = 'en_route'). The customer tracking screen
-- reads these fields from the same order row in real time.
-- Idempotent: run this whole file in the Supabase SQL Editor.

alter table public.orders
  add column if not exists rider_lat double precision,
  add column if not exists rider_lng double precision,
  add column if not exists rider_location_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'orders_rider_lat_range'
  ) then
    alter table public.orders
      add constraint orders_rider_lat_range
      check (rider_lat is null or (rider_lat >= -90 and rider_lat <= 90));
  end if;
  if not exists (
    select 1 from pg_constraint where conname = 'orders_rider_lng_range'
  ) then
    alter table public.orders
      add constraint orders_rider_lng_range
      check (rider_lng is null or (rider_lng >= -180 and rider_lng <= 180));
  end if;
end;
$$;

-- Signed-in riders can write the new fields on live orders. The existing
-- "orders rider update" policy still limits updates to live orders.
grant update (rider_lat, rider_lng, rider_location_at) on public.orders
  to authenticated;

comment on column public.orders.rider_lat is 'Last GPS latitude sent by the rider console while en route (WGS84).';
comment on column public.orders.rider_lng is 'Last GPS longitude sent by the rider console while en route (WGS84).';
comment on column public.orders.rider_location_at is 'When the rider console last sent GPS for this order.';

-- Realtime already streams public.orders with replica identity full, so the
-- tracking screen gets each new GPS point without extra setup.
