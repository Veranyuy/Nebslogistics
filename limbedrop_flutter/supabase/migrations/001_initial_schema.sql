-- NEBS T — initial backend schema
-- Run this whole file in the Supabase SQL Editor.
-- It is idempotent: you can run it again without errors or duplicate rows.

-- ---------------------------------------------------------------------------
-- Extensions
-- ---------------------------------------------------------------------------
create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table if not exists public.cities (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  slug text not null unique,
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.zones (
  id uuid primary key default gen_random_uuid(),
  city_id uuid not null references public.cities (id) on delete cascade,
  name text not null,
  delivery_fee_xaf integer not null default 0 check (delivery_fee_xaf >= 0),
  created_at timestamptz not null default now(),
  unique (city_id, name)
);

create table if not exists public.vendors (
  id uuid primary key default gen_random_uuid(),
  city_id uuid not null references public.cities (id) on delete cascade,
  category text not null check (category in ('food', 'gas', 'local_shop', 'pharmacy')),
  name text not null,
  phone text,
  landmark text,
  is_spotlight boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (city_id, name)
);

create table if not exists public.menu_items (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  name text not null,
  description text,
  price_xaf integer not null default 0 check (price_xaf >= 0),
  is_available boolean not null default true,
  created_at timestamptz not null default now(),
  unique (vendor_id, name)
);

create table if not exists public.riders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references auth.users (id) on delete set null,
  city_id uuid not null references public.cities (id) on delete cascade,
  full_name text not null,
  phone text,
  bike_plate text,
  is_online boolean not null default false,
  role text not null default 'rider' check (role in ('lead', 'rider')),
  created_at timestamptz not null default now(),
  unique (city_id, full_name)
);

create sequence if not exists public.order_tracking_seq start with 4821;

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  tracking_code text not null unique,
  city_id uuid not null references public.cities (id),
  zone_id uuid not null references public.zones (id),
  service_type text not null check (service_type in ('food', 'gas', 'market', 'parcel', 'local_shop', 'pharmacy')),
  customer_name text,
  customer_phone text,
  pickup_landmark text,
  dropoff_landmark text,
  items_json jsonb not null default '[]'::jsonb,
  notes text,
  prescription_url text,
  vendor_amount_xaf integer not null default 0 check (vendor_amount_xaf >= 0),
  delivery_fee_xaf integer not null default 0 check (delivery_fee_xaf >= 0),
  errand_fee_xaf integer not null default 0 check (errand_fee_xaf >= 0),
  payment_method text not null default 'cash' check (payment_method in ('cash', 'mtn_momo', 'orange_money')),
  payment_status text not null default 'pending' check (payment_status in ('pending', 'paid')),
  status text not null default 'confirmed' check (status in ('confirmed', 'assigned', 'sourcing', 'en_route', 'delivered', 'cancelled')),
  rider_id uuid references public.riders (id) on delete set null,
  delay_alert_note text,
  accepted_at timestamptz,
  picked_up_at timestamptz,
  delivered_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists orders_city_status_idx on public.orders (city_id, status);
create index if not exists orders_rider_idx on public.orders (rider_id);
create index if not exists orders_delivered_at_idx on public.orders (delivered_at);
create index if not exists vendors_city_category_idx on public.vendors (city_id, category);
create index if not exists menu_items_vendor_idx on public.menu_items (vendor_id);

-- Auto-generate tracking codes such as NEBS-4821.
create or replace function public.set_order_tracking_code()
returns trigger
language plpgsql
as $$
begin
  if new.tracking_code is null or btrim(new.tracking_code) = '' then
    new.tracking_code := 'NEBS-' || nextval('public.order_tracking_seq');
  end if;
  return new;
end;
$$;

drop trigger if exists orders_set_tracking_code on public.orders;
create trigger orders_set_tracking_code
before insert on public.orders
for each row execute function public.set_order_tracking_code();

-- ---------------------------------------------------------------------------
-- Seed data (idempotent, fixed UUIDs so re-runs update the same rows)
-- ---------------------------------------------------------------------------
insert into public.cities (id, name, slug, is_active) values
  ('00000000-0000-4000-8000-000000000001', 'Limbe', 'limbe', true),
  ('00000000-0000-4000-8000-000000000002', 'Buea', 'buea', false),
  ('00000000-0000-4000-8000-000000000003', 'Tiko', 'tiko', false),
  ('00000000-0000-4000-8000-000000000004', 'Mutengene', 'mutengene', false),
  ('00000000-0000-4000-8000-000000000005', 'Kumba', 'kumba', false)
on conflict (id) do update
  set name = excluded.name, slug = excluded.slug, is_active = excluded.is_active;

insert into public.zones (id, city_id, name, delivery_fee_xaf) values
  ('00000000-0000-4000-8100-000000000001', '00000000-0000-4000-8000-000000000001', 'Half Mile', 500),
  ('00000000-0000-4000-8100-000000000002', '00000000-0000-4000-8000-000000000001', 'Down Beach', 800),
  ('00000000-0000-4000-8100-000000000003', '00000000-0000-4000-8000-000000000001', 'Mile 1', 800),
  ('00000000-0000-4000-8100-000000000004', '00000000-0000-4000-8000-000000000001', 'Mile 2', 1000),
  ('00000000-0000-4000-8100-000000000005', '00000000-0000-4000-8000-000000000001', 'Mile 4', 1200),
  ('00000000-0000-4000-8100-000000000006', '00000000-0000-4000-8000-000000000001', 'Bota / Middle Farms', 1500),
  ('00000000-0000-4000-8100-000000000007', '00000000-0000-4000-8000-000000000001', 'Ngeme', 1500)
on conflict (id) do update
  set city_id = excluded.city_id, name = excluded.name, delivery_fee_xaf = excluded.delivery_fee_xaf;

-- Limbe vendors: food, gas, local shops and pharmacies.
insert into public.vendors (id, city_id, category, name, phone, landmark, is_spotlight, is_active) values
  ('00000000-0000-4000-8200-000000000001', '00000000-0000-4000-8000-000000000001', 'food', 'Half Mile Kitchen & Grill', '+237 675 22 11 01', 'Half Mile, near market junction', true, true),
  ('00000000-0000-4000-8200-000000000002', '00000000-0000-4000-8000-000000000001', 'food', 'Down Beach Grill', '+237 675 22 11 02', 'Down Beach, near lighthouse', true, true),
  ('00000000-0000-4000-8200-000000000003', '00000000-0000-4000-8000-000000000001', 'food', 'Mama Ngeme Chop House', '+237 675 22 11 03', 'Ngeme, beside the main road', false, true),
  ('00000000-0000-4000-8200-000000000004', '00000000-0000-4000-8000-000000000001', 'local_shop', 'Bota Fresh Market', '+237 675 22 11 04', 'Bota / Middle Farms, hospital junction', true, true),
  ('00000000-0000-4000-8200-000000000005', '00000000-0000-4000-8000-000000000001', 'local_shop', 'Limbe Fresh Mart', '+237 675 22 11 05', 'Mile 1, opposite the market gate', false, true),
  ('00000000-0000-4000-8200-000000000006', '00000000-0000-4000-8000-000000000001', 'local_shop', 'Mile 4 Corner Store', '+237 675 22 11 06', 'Mile 4, behind Presbyterian Church', false, true),
  ('00000000-0000-4000-8200-000000000007', '00000000-0000-4000-8000-000000000001', 'pharmacy', 'Bota Care Pharmacy', '+237 675 22 11 07', 'Bota / Middle Farms, near hospital', false, true),
  ('00000000-0000-4000-8200-000000000008', '00000000-0000-4000-8000-000000000001', 'pharmacy', 'Mile 1 Community Pharmacy', '+237 675 22 11 08', 'Mile 1, main road', false, true),
  ('00000000-0000-4000-8200-000000000009', '00000000-0000-4000-8000-000000000001', 'pharmacy', 'Down Beach Health Pharmacy', '+237 675 22 11 09', 'Down Beach, near the market', false, true),
  ('00000000-0000-4000-8200-000000000010', '00000000-0000-4000-8000-000000000001', 'gas', 'TotalEnergies', '+237 675 22 11 10', 'Mile 2, near Total Station', false, true),
  ('00000000-0000-4000-8200-000000000011', '00000000-0000-4000-8000-000000000001', 'gas', 'BOCOM', '+237 675 22 11 11', 'Half Mile, BOCOM depot', false, true),
  ('00000000-0000-4000-8200-000000000012', '00000000-0000-4000-8000-000000000001', 'gas', 'SCTM', '+237 675 22 11 12', 'Down Beach, SCTM depot', false, true),
  ('00000000-0000-4000-8200-000000000013', '00000000-0000-4000-8000-000000000001', 'gas', 'Tradex', '+237 675 22 11 13', 'Half Mile, Tradex depot', false, true)
on conflict (id) do update
  set city_id = excluded.city_id,
      category = excluded.category,
      name = excluded.name,
      phone = excluded.phone,
      landmark = excluded.landmark,
      is_spotlight = excluded.is_spotlight,
      is_active = excluded.is_active;

-- Food menu items.
insert into public.menu_items (id, vendor_id, name, description, price_xaf, is_available) values
  ('00000000-0000-4000-8300-000000000001', '00000000-0000-4000-8200-000000000001', 'Roasted Fish & Plantains', 'Grilled fish with fried plantains and pepper sauce.', 4000, true),
  ('00000000-0000-4000-8300-000000000002', '00000000-0000-4000-8200-000000000001', 'Ndolé with Miondo & Beef', 'Bitterleaf stew, miondo and beef.', 3500, true),
  ('00000000-0000-4000-8300-000000000003', '00000000-0000-4000-8200-000000000001', 'Eru & Water Fufu', 'Eru with water fufu and beef.', 3000, true),
  ('00000000-0000-4000-8300-000000000004', '00000000-0000-4000-8200-000000000001', 'Malta Guinness', 'Chilled malt drink.', 1000, true),
  ('00000000-0000-4000-8300-000000000005', '00000000-0000-4000-8200-000000000001', 'Bottled Water 50cl', 'Cold mineral water.', 500, true),
  ('00000000-0000-4000-8300-000000000011', '00000000-0000-4000-8200-000000000002', 'Grilled Bar Fish', 'Whole bar fish with pepper and onions.', 4500, true),
  ('00000000-0000-4000-8300-000000000012', '00000000-0000-4000-8200-000000000002', 'Grilled Chicken & Plantain', 'Half chicken with fried plantains.', 3500, true),
  ('00000000-0000-4000-8300-000000000013', '00000000-0000-4000-8200-000000000002', 'Prawns & Chips', 'Fresh prawns with chips.', 4000, true),
  ('00000000-0000-4000-8300-000000000014', '00000000-0000-4000-8200-000000000002', 'Bissap Juice', 'Cold hibiscus drink.', 800, true),
  ('00000000-0000-4000-8300-000000000021', '00000000-0000-4000-8200-000000000003', 'Koki Beans & Plantain', 'Steamed koki with ripe plantain.', 2000, true),
  ('00000000-0000-4000-8300-000000000022', '00000000-0000-4000-8200-000000000003', 'Kati Kati with Beef', 'Kati kati served with beef.', 3000, true),
  ('00000000-0000-4000-8300-000000000023', '00000000-0000-4000-8200-000000000003', 'Puff-Puff (6 pcs)', 'Hot puff-puff, six pieces.', 1000, true)
on conflict (id) do update
  set vendor_id = excluded.vendor_id,
      name = excluded.name,
      description = excluded.description,
      price_xaf = excluded.price_xaf,
      is_available = excluded.is_available;

-- Local shop provisions.
insert into public.menu_items (id, vendor_id, name, description, price_xaf, is_available) values
  ('00000000-0000-4000-8300-000000000031', '00000000-0000-4000-8200-000000000004', 'Fresh Tomatoes (basket)', 'One basket of fresh tomatoes.', 1500, true),
  ('00000000-0000-4000-8300-000000000032', '00000000-0000-4000-8200-000000000004', 'Rice 5 kg', 'Bag of local rice, 5 kg.', 6000, true),
  ('00000000-0000-4000-8300-000000000033', '00000000-0000-4000-8200-000000000004', 'Cooking Oil 1 L', 'Vegetable cooking oil, 1 litre.', 1800, true),
  ('00000000-0000-4000-8300-000000000034', '00000000-0000-4000-8200-000000000004', 'Bottled Water (12 pack)', 'Twelve 50cl bottles.', 2400, true),
  ('00000000-0000-4000-8300-000000000035', '00000000-0000-4000-8200-000000000004', 'Detergent 1 kg', 'Washing detergent powder, 1 kg.', 1200, true),
  ('00000000-0000-4000-8300-000000000036', '00000000-0000-4000-8200-000000000004', 'Onions (basket)', 'One basket of onions.', 1300, true),
  ('00000000-0000-4000-8300-000000000041', '00000000-0000-4000-8200-000000000005', 'Fresh Tomatoes (basket)', 'One basket of fresh tomatoes.', 1500, true),
  ('00000000-0000-4000-8300-000000000042', '00000000-0000-4000-8200-000000000005', 'Rice 5 kg', 'Bag of local rice, 5 kg.', 6000, true),
  ('00000000-0000-4000-8300-000000000043', '00000000-0000-4000-8200-000000000005', 'Cooking Oil 1 L', 'Vegetable cooking oil, 1 litre.', 1800, true),
  ('00000000-0000-4000-8300-000000000044', '00000000-0000-4000-8200-000000000005', 'Detergent 1 kg', 'Washing detergent powder, 1 kg.', 1200, true),
  ('00000000-0000-4000-8300-000000000051', '00000000-0000-4000-8200-000000000006', 'Bread (loaf)', 'Fresh baked loaf.', 800, true),
  ('00000000-0000-4000-8300-000000000052', '00000000-0000-4000-8200-000000000006', 'Bottled Water (12 pack)', 'Twelve 50cl bottles.', 2400, true),
  ('00000000-0000-4000-8300-000000000053', '00000000-0000-4000-8200-000000000006', 'Onions (basket)', 'One basket of onions.', 1300, true),
  ('00000000-0000-4000-8300-000000000054', '00000000-0000-4000-8200-000000000006', 'Malta Guinness', 'Chilled malt drink.', 1000, true)
on conflict (id) do update
  set vendor_id = excluded.vendor_id,
      name = excluded.name,
      description = excluded.description,
      price_xaf = excluded.price_xaf,
      is_available = excluded.is_available;

-- Gas cylinder options per gas vendor.
insert into public.menu_items (id, vendor_id, name, description, price_xaf, is_available) values
  ('00000000-0000-4000-8300-000000000061', '00000000-0000-4000-8200-000000000010', '6 kg Gas Swap', 'Empty 6 kg cylinder swap.', 3200, true),
  ('00000000-0000-4000-8300-000000000062', '00000000-0000-4000-8200-000000000010', '12.5 kg Gas Swap', 'Empty 12.5 kg cylinder swap.', 6500, true),
  ('00000000-0000-4000-8300-000000000063', '00000000-0000-4000-8200-000000000010', '6 kg New Cylinder + Gas', 'New 6 kg cylinder filled with gas.', 25200, true),
  ('00000000-0000-4000-8300-000000000064', '00000000-0000-4000-8200-000000000010', '12.5 kg New Cylinder + Gas', 'New 12.5 kg cylinder filled with gas.', 28500, true),
  ('00000000-0000-4000-8300-000000000071', '00000000-0000-4000-8200-000000000011', '6 kg Gas Swap', 'Empty 6 kg cylinder swap.', 3200, true),
  ('00000000-0000-4000-8300-000000000072', '00000000-0000-4000-8200-000000000011', '12.5 kg Gas Swap', 'Empty 12.5 kg cylinder swap.', 6500, true),
  ('00000000-0000-4000-8300-000000000073', '00000000-0000-4000-8200-000000000011', '6 kg New Cylinder + Gas', 'New 6 kg cylinder filled with gas.', 25200, true),
  ('00000000-0000-4000-8300-000000000074', '00000000-0000-4000-8200-000000000011', '12.5 kg New Cylinder + Gas', 'New 12.5 kg cylinder filled with gas.', 28500, true),
  ('00000000-0000-4000-8300-000000000081', '00000000-0000-4000-8200-000000000012', '6 kg Gas Swap', 'Empty 6 kg cylinder swap.', 3200, true),
  ('00000000-0000-4000-8300-000000000082', '00000000-0000-4000-8200-000000000012', '12.5 kg Gas Swap', 'Empty 12.5 kg cylinder swap.', 6500, true),
  ('00000000-0000-4000-8300-000000000083', '00000000-0000-4000-8200-000000000012', '6 kg New Cylinder + Gas', 'New 6 kg cylinder filled with gas.', 25200, true),
  ('00000000-0000-4000-8300-000000000084', '00000000-0000-4000-8200-000000000012', '12.5 kg New Cylinder + Gas', 'New 12.5 kg cylinder filled with gas.', 28500, true),
  ('00000000-0000-4000-8300-000000000091', '00000000-0000-4000-8200-000000000013', '6 kg Gas Swap', 'Empty 6 kg cylinder swap.', 3200, true),
  ('00000000-0000-4000-8300-000000000092', '00000000-0000-4000-8200-000000000013', '12.5 kg Gas Swap', 'Empty 12.5 kg cylinder swap.', 6500, true),
  ('00000000-0000-4000-8300-000000000093', '00000000-0000-4000-8200-000000000013', '6 kg New Cylinder + Gas', 'New 6 kg cylinder filled with gas.', 25200, true),
  ('00000000-0000-4000-8300-000000000094', '00000000-0000-4000-8200-000000000013', '12.5 kg New Cylinder + Gas', 'New 12.5 kg cylinder filled with gas.', 28500, true)
on conflict (id) do update
  set vendor_id = excluded.vendor_id,
      name = excluded.name,
      description = excluded.description,
      price_xaf = excluded.price_xaf,
      is_available = excluded.is_available;

-- Pharmacy shelf items (shown as example requests).
insert into public.menu_items (id, vendor_id, name, description, price_xaf, is_available) values
  ('00000000-0000-4000-8300-000000000101', '00000000-0000-4000-8200-000000000007', 'Malaria Test Kit', 'Rapid malaria test kit.', 1500, true),
  ('00000000-0000-4000-8300-000000000102', '00000000-0000-4000-8200-000000000007', 'Paracetamol 500 mg', 'Pain and fever relief, 12 tablets.', 500, true),
  ('00000000-0000-4000-8300-000000000111', '00000000-0000-4000-8200-000000000008', 'Malaria Test Kit', 'Rapid malaria test kit.', 1500, true),
  ('00000000-0000-4000-8300-000000000112', '00000000-0000-4000-8200-000000000008', 'Oral Rehydration Salts', 'Rehydration sachets.', 600, true),
  ('00000000-0000-4000-8300-000000000121', '00000000-0000-4000-8200-000000000009', 'Paracetamol 500 mg', 'Pain and fever relief, 12 tablets.', 500, true),
  ('00000000-0000-4000-8300-000000000122', '00000000-0000-4000-8200-000000000009', 'Vitamin C Tablets', 'Vitamin C 500 mg, 20 tablets.', 1200, true)
on conflict (id) do update
  set vendor_id = excluded.vendor_id,
      name = excluded.name,
      description = excluded.description,
      price_xaf = excluded.price_xaf,
      is_available = excluded.is_available;

-- Limbe riders. user_id stays null until a rider account is linked (see below).
insert into public.riders (id, city_id, full_name, phone, bike_plate, is_online, role) values
  ('00000000-0000-4000-8400-000000000001', '00000000-0000-4000-8000-000000000001', 'Dr. Samuel Bike', '+237 675 22 11 00', 'Bike #1', true, 'lead'),
  ('00000000-0000-4000-8400-000000000002', '00000000-0000-4000-8000-000000000001', 'Rider Emmanuel', '+237 675 22 11 22', 'Bike #2', true, 'rider')
on conflict (id) do update
  set city_id = excluded.city_id,
      full_name = excluded.full_name,
      phone = excluded.phone,
      bike_plate = excluded.bike_plate,
      role = excluded.role;

-- ---------------------------------------------------------------------------
-- Helper functions
-- ---------------------------------------------------------------------------
create or replace function public.is_rider()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.riders r where r.user_id = auth.uid()
  );
$$;

-- Guest checkout helper: read one order by its tracking code.
create or replace function public.get_order_by_tracking_code(p_code text)
returns setof public.orders
language sql
stable
security definer
set search_path = public
as $$
  select * from public.orders where tracking_code = p_code limit 1;
$$;

-- Customer cancel helper: only live orders can be cancelled.
create or replace function public.cancel_order_by_code(p_code text)
returns public.orders
language sql
security definer
set search_path = public
as $$
  update public.orders
     set status = 'cancelled', cancelled_at = now()
   where tracking_code = p_code
     and status not in ('delivered', 'cancelled')
  returning *;
$$;

-- The daily totals are computed in the app from today's delivered rows.
drop function if exists public.rider_daily_totals(uuid);

revoke all on function public.get_order_by_tracking_code(text) from public;
revoke all on function public.cancel_order_by_code(text) from public;
grant execute on function public.get_order_by_tracking_code(text) to anon, authenticated;
grant execute on function public.cancel_order_by_code(text) to anon, authenticated;
grant execute on function public.is_rider() to authenticated;

-- Table privileges. Row-Level Security below decides which rows are visible.
grant usage on schema public to anon, authenticated;
revoke all on public.cities, public.zones, public.vendors, public.menu_items,
  public.riders, public.orders from anon, authenticated;
revoke all on sequence public.order_tracking_seq from anon, authenticated;
grant select on public.cities, public.zones, public.vendors, public.menu_items,
  public.riders, public.orders to anon, authenticated;
grant insert on public.orders to anon, authenticated;
-- Signed-in riders can change only the order fields the console sends.
grant update (status, rider_id, delay_alert_note, accepted_at, picked_up_at,
  delivered_at) on public.orders to authenticated;
grant update (is_online) on public.riders to authenticated;
grant usage, select on sequence public.order_tracking_seq to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Row-Level Security
-- ---------------------------------------------------------------------------
alter table public.cities enable row level security;
alter table public.zones enable row level security;
alter table public.vendors enable row level security;
alter table public.menu_items enable row level security;
alter table public.riders enable row level security;
alter table public.orders enable row level security;

-- cities: public read (the app shows coming-soon cities).
drop policy if exists "cities public read" on public.cities;
create policy "cities public read" on public.cities
  for select to anon, authenticated using (true);

-- zones: public read for active cities.
drop policy if exists "zones public read" on public.zones;
create policy "zones public read" on public.zones
  for select to anon, authenticated
  using (exists (
    select 1 from public.cities c where c.id = zones.city_id and c.is_active
  ));

-- vendors: public read only active vendors.
drop policy if exists "vendors public read active" on public.vendors;
create policy "vendors public read active" on public.vendors
  for select to anon, authenticated using (is_active);

-- menu_items: public read only available items of active vendors.
drop policy if exists "menu_items public read active" on public.menu_items;
create policy "menu_items public read active" on public.menu_items
  for select to anon, authenticated
  using (
    is_available
    and exists (
      select 1 from public.vendors v
       where v.id = menu_items.vendor_id and v.is_active
    )
  );

-- riders: public read of names/plates for tracking, riders can update own row.
drop policy if exists "riders public read" on public.riders;
create policy "riders public read" on public.riders
  for select to anon, authenticated using (true);

drop policy if exists "riders update own" on public.riders;
create policy "riders update own" on public.riders
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- orders: guest checkout insert without sign-up.
drop policy if exists "orders public insert" on public.orders;
create policy "orders public insert" on public.orders
  for insert to anon, authenticated
  with check (
    status = 'confirmed'
    and payment_status = 'pending'
    and rider_id is null
    and accepted_at is null
    and picked_up_at is null
    and delivered_at is null
    and cancelled_at is null
    and exists (
      select 1 from public.zones z
        join public.cities c on c.id = z.city_id
       where z.id = orders.zone_id
         and z.city_id = orders.city_id
         and c.is_active
    )
  );

-- orders: public read so the live tracking stream works with a tracking code.
-- (The tracking code is the demo access key; use the RPC above for one-order reads.)
drop policy if exists "orders public read" on public.orders;
create policy "orders public read" on public.orders
  for select to anon, authenticated using (true);

-- orders: authenticated riders can update live orders, never cancelled ones.
drop policy if exists "orders rider update" on public.orders;
create policy "orders rider update" on public.orders
  for update to authenticated
  using (public.is_rider() and status not in ('delivered', 'cancelled'))
  with check (public.is_rider() and status <> 'cancelled');

-- ---------------------------------------------------------------------------
-- Realtime
-- ---------------------------------------------------------------------------
alter table public.orders replica identity full;
alter table public.riders replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'riders'
  ) then
    alter publication supabase_realtime add table public.riders;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- After you run this file
-- ---------------------------------------------------------------------------
-- 1. Create the rider login in Supabase Dashboard -> Authentication -> Users
--    (for example dr.samuel@nebst.cm with a password).
-- 2. Link that auth user to the seeded rider row:
--
--    update public.riders
--       set user_id = (select id from auth.users where email = 'dr.samuel@nebst.cm')
--     where full_name = 'Dr. Samuel Bike';
--
-- 3. Put the project URL and the anon / publishable key in the app build:
--    flutter build web --release \
--      --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
--      --dart-define=SUPABASE_ANON_KEY=<anon-or-publishable-key>
