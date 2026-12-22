-- Home Business Spotlight: swap the third spotlight shop to
-- "Bota Bakery & Provisions" (Half Mile). Idempotent.

insert into public.vendors (id, city_id, category, name, phone, landmark, is_spotlight, is_active) values
  ('00000000-0000-4000-8200-000000000014', '00000000-0000-4000-8000-000000000001', 'food', 'Bota Bakery & Provisions', '+237 675 22 11 14', 'Half Mile, beside the bakery', true, true)
on conflict (id) do update
  set city_id = excluded.city_id,
      category = excluded.category,
      name = excluded.name,
      phone = excluded.phone,
      landmark = excluded.landmark,
      is_spotlight = excluded.is_spotlight,
      is_active = excluded.is_active;

update public.vendors
  set is_spotlight = false
  where id = '00000000-0000-4000-8200-000000000004';

insert into public.menu_items (id, vendor_id, name, description, price_xaf, is_available) values
  ('00000000-0000-4000-8300-000000000111', '00000000-0000-4000-8200-000000000014', 'Fresh Bread Loaf', 'Warm bakery loaf, baked today.', 800, true),
  ('00000000-0000-4000-8300-000000000112', '00000000-0000-4000-8200-000000000014', 'Puff-Puff (6 pcs)', 'Hot puff-puff, six pieces.', 1000, true),
  ('00000000-0000-4000-8300-000000000113', '00000000-0000-4000-8200-000000000014', 'Malta Guinness', 'Chilled malt drink.', 1000, true)
on conflict (id) do update
  set vendor_id = excluded.vendor_id,
      name = excluded.name,
      description = excluded.description,
      price_xaf = excluded.price_xaf,
      is_available = excluded.is_available;
