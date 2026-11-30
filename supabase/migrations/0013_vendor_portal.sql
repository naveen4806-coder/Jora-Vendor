-- Additive vendor portal migration. It also supplies the minimum shared
-- catalogue foundation when this is a new or partially migrated project.
create extension if not exists pgcrypto;
do $$ begin
  create type public.jora_role as enum ('customer', 'vendor', 'delivery_partner', 'admin');
exception when duplicate_object then null;
end $$;
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.jora_role not null default 'customer', full_name text not null default '',
  email text not null default '', phone text not null default '', address text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.shops (
  id uuid primary key default gen_random_uuid(), owner_id uuid references public.profiles(id) on delete cascade,
  name text not null, description text not null default '', address text not null default '',
  phone text not null default '', hours text not null default '', image_url text, banner_url text,
  latitude numeric, longitude numeric, rating numeric not null default 0, active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
alter table public.shops enable row level security;
drop policy if exists "profiles own row" on public.profiles;
create policy "profiles own row" on public.profiles for all using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists "public catalog shops" on public.shops;
create policy "public catalog shops" on public.shops for select using (active = true);
do $$ begin
  create type public.order_status as enum ('placed', 'confirmed', 'packed', 'handed_to_delivery_partner', 'out_for_delivery', 'delivered', 'cancelled', 'refunded');
exception when duplicate_object then null;
end $$;
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(), shop_id uuid references public.shops(id) on delete cascade,
  name text not null, description text not null default '', category text not null default 'General',
  price numeric(12,2) not null check (price >= 0), image_url text, stock integer not null default 0 check (stock >= 0),
  active boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
-- Older Jora catalogues used `is_active`; expose the shared `active` field too.
alter table public.products add column if not exists active boolean not null default true;
do $$ begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'products' and column_name = 'is_active') then
    execute 'update public.products set active = is_active where is_active is not null';
  end if;
end $$;
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(), customer_id uuid references public.profiles(id), shop_id uuid references public.shops(id),
  shop_name text not null default '', items jsonb not null default '[]'::jsonb, subtotal numeric(12,2) not null default 0,
  delivery_fee numeric(12,2) not null default 0, total numeric(12,2) not null default 0,
  delivery_address text not null default '', delivery_lat numeric, delivery_lng numeric, phone text not null default '',
  status public.order_status not null default 'placed', rider_id uuid references public.profiles(id),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null, body text not null default '', read_at timestamptz, created_at timestamptz not null default now()
);
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.notifications enable row level security;
drop policy if exists "public catalog products" on public.products;
create policy "public catalog products" on public.products for select using (active = true);
drop policy if exists "notifications own rows" on public.notifications;
create policy "notifications own rows" on public.notifications for select using (user_id = auth.uid());
create table if not exists public.vendors (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  shop_id uuid unique references public.shops(id) on delete set null,
  shop_name text not null default '', phone text not null default '', address text not null default '',
  lat numeric, lng numeric, pincode text not null default '', is_open boolean not null default false,
  logo_url text, description text not null default '', hours text not null default '',
  documents jsonb not null default '{}'::jsonb, verification_status text not null default 'pending',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
-- `vendors` may already exist from an earlier portal migration. CREATE TABLE
-- IF NOT EXISTS does not reconcile its columns, so add the shared-catalogue
-- link explicitly before later policies and application queries use it.
alter table public.vendors add column if not exists owner_id uuid references public.profiles(id) on delete cascade;
do $$ begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'vendors' and column_name = 'user_id') then
    execute 'update public.vendors set owner_id = user_id::uuid where owner_id is null and user_id is not null';
  end if;
end $$;
alter table public.vendors add column if not exists shop_id uuid references public.shops(id) on delete set null;
create unique index if not exists vendors_shop_id_unique_idx on public.vendors(shop_id) where shop_id is not null;
-- Likewise, preserve an older product table while adding the shared shop link.
alter table public.products add column if not exists shop_id uuid references public.shops(id) on delete cascade;
alter table public.products add column if not exists is_available boolean not null default true;
alter table public.products add column if not exists tax_rate numeric(6,3) not null default 0;
alter table public.products add column if not exists max_per_user integer;
alter table public.orders add column if not exists vendor_id uuid references public.profiles(id);
create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null, vendor_id uuid not null references public.profiles(id),
  name text not null, quantity integer not null check (quantity > 0), price numeric(12,2) not null check (price >= 0),
  tax_rate numeric(6,3) not null default 0, created_at timestamptz not null default now()
);
-- Existing customer schemas may already have order_items without vendor scope.
alter table public.order_items add column if not exists vendor_id uuid references public.profiles(id);
create table if not exists public.platform_settings (
  id boolean primary key default true check (id), vendor_platform_fee numeric(12,2),
  vendor_fee_editable boolean not null default false, updated_at timestamptz not null default now()
);
create table if not exists public.complaints (
  id uuid primary key default gen_random_uuid(), order_id uuid references public.orders(id) on delete set null,
  vendor_id uuid references public.profiles(id) on delete cascade, author_id uuid not null references public.profiles(id),
  subject text not null, body text not null, status text not null default 'open', created_at timestamptz not null default now()
);
alter table public.complaints add column if not exists vendor_id uuid references public.profiles(id) on delete cascade;
alter table public.complaints add column if not exists author_id uuid references public.profiles(id) on delete cascade;
create table if not exists public.complaint_replies (
  id uuid primary key default gen_random_uuid(), complaint_id uuid not null references public.complaints(id) on delete cascade,
  author_id uuid not null references public.profiles(id), body text not null, created_at timestamptz not null default now()
);
alter table public.complaint_replies add column if not exists complaint_id uuid references public.complaints(id) on delete cascade;
alter table public.complaint_replies add column if not exists author_id uuid references public.profiles(id) on delete cascade;
create table if not exists public.partner_locations (
  partner_id uuid primary key references public.profiles(id) on delete cascade, lat numeric not null, lng numeric not null,
  active_order_id uuid references public.orders(id) on delete set null, updated_at timestamptz not null default now()
);
alter table public.partner_locations add column if not exists active_order_id uuid references public.orders(id) on delete set null;
create table if not exists public.vendor_settlements (
  vendor_id uuid primary key references public.profiles(id) on delete cascade, account_holder text not null,
  bank_name text not null, account_number text not null, ifsc text not null, upi_id text, updated_at timestamptz not null default now()
);
alter table public.vendor_settlements add column if not exists vendor_id uuid references public.profiles(id) on delete cascade;
create index if not exists products_vendor_shop_idx on public.products(shop_id);
create index if not exists orders_vendor_created_idx on public.orders(vendor_id, created_at desc);
create index if not exists order_items_vendor_idx on public.order_items(vendor_id);

-- New vendor signups get the vendor role; no browser may choose an admin role.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, email, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name', ''), coalesce(new.email, ''), case when new.raw_user_meta_data->>'role' = 'vendor' then 'vendor'::public.jora_role else 'customer'::public.jora_role end)
  on conflict (id) do nothing;
  return new;
end; $$;

alter table public.vendors enable row level security;
alter table public.order_items enable row level security;
alter table public.platform_settings enable row level security;
alter table public.complaints enable row level security;
alter table public.complaint_replies enable row level security;
alter table public.partner_locations enable row level security;
alter table public.vendor_settlements enable row level security;
drop policy if exists "vendors manage own record" on public.vendors;
create policy "vendors manage own record" on public.vendors for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists "vendors manage own shops" on public.shops;
create policy "vendors manage own shops" on public.shops for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists "vendors manage own products" on public.products;
create policy "vendors manage own products" on public.products for all using (exists (select 1 from public.shops s where s.id = products.shop_id and s.owner_id = auth.uid())) with check (exists (select 1 from public.shops s where s.id = products.shop_id and s.owner_id = auth.uid()));
drop policy if exists "vendors read own order items" on public.order_items;
create policy "vendors read own order items" on public.order_items for select using (vendor_id = auth.uid());
drop policy if exists "vendors read own complaints" on public.complaints;
create policy "vendors read own complaints" on public.complaints for select using (vendor_id = auth.uid() or author_id = auth.uid());
drop policy if exists "complaint participants read replies" on public.complaint_replies;
create policy "complaint participants read replies" on public.complaint_replies for select using (exists (select 1 from public.complaints c where c.id = complaint_id and (c.vendor_id = auth.uid() or c.author_id = auth.uid())));
drop policy if exists "complaint participants add replies" on public.complaint_replies;
create policy "complaint participants add replies" on public.complaint_replies for insert with check (author_id = auth.uid() and exists (select 1 from public.complaints c where c.id = complaint_id and (c.vendor_id = auth.uid() or c.author_id = auth.uid())));
drop policy if exists "vendors own settlements" on public.vendor_settlements;
create policy "vendors own settlements" on public.vendor_settlements for all using (vendor_id = auth.uid()) with check (vendor_id = auth.uid());
drop policy if exists "vendors see assigned partner locations" on public.partner_locations;
create policy "vendors see assigned partner locations" on public.partner_locations for select using (exists (select 1 from public.orders o where o.id = active_order_id and o.vendor_id = auth.uid()));
drop policy if exists "vendor read platform settings" on public.platform_settings;
create policy "vendor read platform settings" on public.platform_settings for select using (exists (select 1 from public.profiles where id = auth.uid() and role = 'vendor'));

create or replace function public.vendor_transition(p_order_id uuid, p_next text) returns public.orders language plpgsql security definer set search_path = public as $$
declare o public.orders;
begin
  select * into o from public.orders where id = p_order_id for update;
  if not found or o.vendor_id <> auth.uid() then raise exception 'Order not found'; end if;
  if (p_next = 'confirmed' and o.status <> 'placed') or (p_next = 'packed' and o.status not in ('confirmed', 'preparing')) or (p_next = 'cancelled' and o.status not in ('placed', 'confirmed', 'preparing')) then raise exception 'Invalid vendor order transition'; end if;
  update public.orders set status = p_next::public.order_status, updated_at = now() where id = p_order_id returning * into o;
  return o;
end; $$;
create or replace function public.vendor_accept_order(p_order_id uuid) returns public.orders language sql security definer set search_path = public as $$ select public.vendor_transition(p_order_id, 'confirmed') $$;
create or replace function public.vendor_reject_order(p_order_id uuid) returns public.orders language sql security definer set search_path = public as $$ select public.vendor_transition(p_order_id, 'cancelled') $$;
create or replace function public.mark_order_ready(p_order_id uuid) returns public.orders language sql security definer set search_path = public as $$ select public.vendor_transition(p_order_id, 'packed') $$;
revoke all on function public.vendor_transition(uuid, text) from public, anon;
grant execute on function public.vendor_accept_order(uuid), public.vendor_reject_order(uuid), public.mark_order_ready(uuid) to authenticated;

insert into storage.buckets (id, name, public) values ('product-images', 'product-images', true) on conflict (id) do update set public = true;
drop policy if exists "vendors store product images by owner folder" on storage.objects;
create policy "vendors store product images by owner folder" on storage.objects for all to authenticated using (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text) with check (bucket_id = 'product-images' and (storage.foldername(name))[1] = auth.uid()::text);
do $$ begin alter publication supabase_realtime add table public.orders; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.notifications; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.complaint_replies; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.partner_locations; exception when duplicate_object then null; end $$;
