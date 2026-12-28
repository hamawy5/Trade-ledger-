-- TradeLedger Phase 2.1: Pack/Unit Conversion (carton ↔ pcs) & Material Variants (e.g. Lead Roll: 150g, 200g, 250g)
-- Safe & idempotent: run once in Supabase SQL Editor.

alter table public.store_materials
  add column if not exists pack_unit text not null default '',
  add column if not exists units_per_pack numeric(14,2) not null default 1 check (units_per_pack > 0),
  add column if not exists variants jsonb not null default '[]'::jsonb;

alter table public.store_voucher_items
  add column if not exists variant_id text not null default '',
  add column if not exists variant_label text not null default '',
  add column if not exists entered_unit text not null default '',
  add column if not exists entered_qty numeric(14,2) not null default 0;
