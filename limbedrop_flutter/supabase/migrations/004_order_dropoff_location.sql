-- Saved drop-off point for orders placed with Use Present Location.
-- The customer tracking map and the rider task map use these coordinates as
-- the drop-off point when present, and fall back to the zone centre when null.
-- Idempotent: run this whole file in the Supabase SQL Editor.

alter table public.orders
  add column if not exists dropoff_lat double precision,
  add column if not exists dropoff_lng double precision;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'orders_dropoff_lat_range'
  ) then
    alter table public.orders
      add constraint orders_dropoff_lat_range
      check (dropoff_lat is null or (dropoff_lat >= -90 and dropoff_lat <= 90));
  end if;
  if not exists (
    select 1 from pg_constraint where conname = 'orders_dropoff_lng_range'
  ) then
    alter table public.orders
      add constraint orders_dropoff_lng_range
      check (dropoff_lng is null or (dropoff_lng >= -180 and dropoff_lng <= 180));
  end if;
end;
$$;

comment on column public.orders.dropoff_lat is 'Customer drop-off latitude saved from Use Present Location (WGS84).';
comment on column public.orders.dropoff_lng is 'Customer drop-off longitude saved from Use Present Location (WGS84).';

-- Table-level insert and select grants on public.orders already cover these
-- new nullable columns, and the public read policy keeps tracking working.
