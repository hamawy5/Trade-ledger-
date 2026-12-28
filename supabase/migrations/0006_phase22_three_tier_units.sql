-- TradeLedger Phase 2.2: 3-Tier Unit Conversion (e.g. 1 carton = 4 packet = 40 pcs)
-- Safe & idempotent: run once in Supabase SQL Editor.

alter table public.store_materials
  add column if not exists mid_unit text not null default '',
  add column if not exists units_per_mid numeric(14,2) not null default 1 check (units_per_mid > 0);
