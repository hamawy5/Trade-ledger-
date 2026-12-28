-- TradeLedger Phase 2: StoreHouse — Pure Store Management (No ETB Debt Side-Effects)
-- Run this migration once in Supabase SQL Editor. Safe & idempotent.

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Store Tables
-- -----------------------------------------------------------------------------

create table if not exists public.store_materials (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  category text not null default '',
  unit text not null default 'pcs',
  low_stock_threshold numeric(14,2) not null default 5 check (low_stock_threshold >= 0),
  current_qty numeric(14,2) not null default 0,
  notes text not null default '',
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_store_materials_business
  on public.store_materials (business_id, name);

create table if not exists public.store_vouchers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  voucher_no text not null,
  type text not null check (type in ('stockIn', 'stockOut', 'adjustment')),
  party_label text not null default '',
  note text not null default '',
  voucher_date timestamptz not null default now(),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_store_vouchers_business_date
  on public.store_vouchers (business_id, voucher_date desc);

create table if not exists public.store_voucher_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  voucher_id uuid not null references public.store_vouchers(id) on delete cascade,
  material_id uuid references public.store_materials(id) on delete set null,
  material_name text not null,
  unit text not null default 'pcs',
  qty_delta numeric(14,2) not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_store_voucher_items_voucher
  on public.store_voucher_items (voucher_id);

-- -----------------------------------------------------------------------------
-- 2. Row-Level Security (RLS)
-- -----------------------------------------------------------------------------

alter table public.store_materials enable row level security;
alter table public.store_vouchers enable row level security;
alter table public.store_voucher_items enable row level security;

drop policy if exists "store_materials_select" on public.store_materials;
create policy "store_materials_select" on public.store_materials
  for select using (business_id = public.current_business_id());

drop policy if exists "store_materials_insert" on public.store_materials;
create policy "store_materials_insert" on public.store_materials
  for insert with check (business_id = public.current_business_id());

drop policy if exists "store_materials_update" on public.store_materials;
create policy "store_materials_update" on public.store_materials
  for update using (business_id = public.current_business_id());

drop policy if exists "store_materials_delete_admin" on public.store_materials;
create policy "store_materials_delete_admin" on public.store_materials
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

drop policy if exists "store_vouchers_select" on public.store_vouchers;
create policy "store_vouchers_select" on public.store_vouchers
  for select using (business_id = public.current_business_id());

drop policy if exists "store_vouchers_insert" on public.store_vouchers;
create policy "store_vouchers_insert" on public.store_vouchers
  for insert with check (business_id = public.current_business_id());

drop policy if exists "store_vouchers_delete_admin" on public.store_vouchers;
create policy "store_vouchers_delete_admin" on public.store_vouchers
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

drop policy if exists "store_voucher_items_select" on public.store_voucher_items;
create policy "store_voucher_items_select" on public.store_voucher_items
  for select using (business_id = public.current_business_id());

drop policy if exists "store_voucher_items_insert" on public.store_voucher_items;
create policy "store_voucher_items_insert" on public.store_voucher_items
  for insert with check (business_id = public.current_business_id());

drop policy if exists "store_voucher_items_delete_admin" on public.store_voucher_items;
create policy "store_voucher_items_delete_admin" on public.store_voucher_items
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

-- -----------------------------------------------------------------------------
-- 3. Explicit Grants (required on newer Supabase projects)
-- -----------------------------------------------------------------------------

grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on table public.store_materials to authenticated, service_role;
grant select, insert, update, delete on table public.store_vouchers to authenticated, service_role;
grant select, insert, update, delete on table public.store_voucher_items to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- 4. Enable Realtime Sync (safe if re-run)
-- -----------------------------------------------------------------------------

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'store_materials'
  ) then
    alter publication supabase_realtime add table public.store_materials;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'store_vouchers'
  ) then
    alter publication supabase_realtime add table public.store_vouchers;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'store_voucher_items'
  ) then
    alter publication supabase_realtime add table public.store_voucher_items;
  end if;
end $$;
