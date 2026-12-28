-- TradeLedger Phase 1.6: Own Business Accounts for automatic 3-way payment direction
-- Run this in Supabase SQL Editor:

alter table public.businesses
  add column if not exists own_accounts jsonb not null default '[]'::jsonb;

-- Optional: store sender_account on receipt_submissions for even smarter matching
alter table public.receipt_submissions
  add column if not exists sender_account text not null default '';

alter table public.payments
  add column if not exists sender_account text not null default '';
