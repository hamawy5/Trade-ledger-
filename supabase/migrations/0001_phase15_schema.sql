-- TradeLedger Phase 1.5: Multi-Admin, Approval Limits, Receipt OCR & Live Sync
-- Run this migration in your Supabase project SQL Editor (or via `supabase db push`).

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Core Tables
-- -----------------------------------------------------------------------------

create table if not exists public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'TradeLedger',
  default_credit_days integer not null default 14 check (default_credit_days between 1 and 365),
  opening_cash numeric(14,2) not null default 0,
  language text not null default 'en' check (language in ('en', 'am')),
  default_employee_approval_limit numeric(14,2) not null default 20000 check (default_employee_approval_limit >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  full_name text not null,
  role text not null default 'employee' check (role in ('admin', 'employee')),
  -- If NULL for an employee, falls back to businesses.default_employee_approval_limit
  approval_limit_etb numeric(14,2) check (approval_limit_etb is null or approval_limit_etb >= 0),
  telegram_user_id bigint unique,
  language text not null default 'en' check (language in ('en', 'am')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.contacts (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  role text not null check (role in ('customer', 'importer', 'both')),
  phone text not null default '',
  address text not null default '',
  credit_limit numeric(14,2) not null default 0,
  bank_info text not null default '',
  notes text not null default '',
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.ledger_entries (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  type text not null check (type in ('importerIntake', 'customerSale')),
  contact_id uuid not null references public.contacts(id) on delete cascade,
  linked_importer_id uuid references public.contacts(id) on delete set null,
  item_summary text not null,
  amount numeric(14,2) not null check (amount > 0),
  issue_date timestamptz not null default now(),
  due_date timestamptz not null,
  note text not null default '',
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  type text not null check (type in ('directToImporter', 'customerToTrader', 'traderToImporter')),
  amount numeric(14,2) not null check (amount > 0),
  fee_amount numeric(14,2) not null default 0,
  customer_id uuid references public.contacts(id) on delete set null,
  importer_id uuid references public.contacts(id) on delete set null,
  channel text not null check (channel in ('cbe', 'telebirr', 'awash', 'abyssinia', 'cash', 'other')),
  reference_no text not null default '',
  sender_name text not null default '',
  receiver_name text not null default '',
  receiver_account text not null default '',
  paid_at timestamptz,
  verification_status text not null default 'pending' check (verification_status in ('pending', 'confirmed', 'disputed')),
  approval_status text not null default 'approved' check (approval_status in ('pending_approval', 'approved', 'rejected')),
  source text not null default 'app' check (source in ('app', 'telegram')),
  receipt_image_path text,
  receipt_sha256 text,
  risk_flags jsonb not null default '[]'::jsonb,
  confidence numeric(4,3),
  date timestamptz not null default now(),
  note text not null default '',
  created_by uuid references public.profiles(id) on delete set null,
  approved_by uuid references public.profiles(id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now()
);

-- Prevent duplicate reference numbers among non-rejected payments per business
create unique index if not exists idx_payments_unique_ref
  on public.payments (business_id, upper(trim(reference_no)))
  where trim(reference_no) <> '' and approval_status <> 'rejected';

create index if not exists idx_payments_business_date
  on public.payments (business_id, date desc);

create table if not exists public.receipt_submissions (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  telegram_chat_id bigint not null,
  telegram_message_id bigint not null,
  telegram_user_id bigint not null,
  submitted_by uuid references public.profiles(id) on delete set null,
  image_path text not null,
  image_sha256 text not null,
  extracted_json jsonb not null default '{}'::jsonb,
  sender_name text not null default '',
  receiver_name text not null default '',
  receiver_account text not null default '',
  amount numeric(14,2),
  fee_amount numeric(14,2) not null default 0,
  paid_at timestamptz,
  channel text not null default 'other' check (channel in ('cbe', 'telebirr', 'awash', 'abyssinia', 'cash', 'other')),
  reference_no text not null default '',
  note text not null default '',
  suggested_payment_type text not null default 'directToImporter' check (suggested_payment_type in ('directToImporter', 'customerToTrader', 'traderToImporter')),
  matched_customer_id uuid references public.contacts(id) on delete set null,
  matched_importer_id uuid references public.contacts(id) on delete set null,
  duplicate_of_payment_id uuid references public.payments(id) on delete set null,
  risk_flags jsonb not null default '[]'::jsonb,
  confidence numeric(4,3),
  requires_admin boolean not null default false,
  language text not null default 'en' check (language in ('en', 'am')),
  status text not null default 'pending_review' check (status in ('pending_review', 'approved', 'rejected')),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_payment_id uuid references public.payments(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_receipt_submissions_business_status
  on public.receipt_submissions (business_id, status, created_at desc);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  actor_name text not null default '',
  action text not null,
  entity_type text not null,
  entity_id text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 2. Security Helper Functions (No RLS Recursion)
-- -----------------------------------------------------------------------------

create or replace function public.current_business_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select business_id from public.profiles where id = auth.uid() and is_active = true limit 1;
$$;

create or replace function public.is_business_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and is_active = true
  );
$$;

create or replace function public.effective_approval_limit(p_user_id uuid)
returns numeric
language sql
stable
security definer
set search_path = public
as $$
  select case
    when p.role = 'admin' then 999999999999::numeric
    else coalesce(p.approval_limit_etb, b.default_employee_approval_limit, 0)
  end
  from public.profiles p
  join public.businesses b on b.id = p.business_id
  where p.id = p_user_id and p.is_active = true;
$$;

-- -----------------------------------------------------------------------------
-- 3. Row-Level Security (RLS)
-- -----------------------------------------------------------------------------

alter table public.businesses enable row level security;
alter table public.profiles enable row level security;
alter table public.contacts enable row level security;
alter table public.ledger_entries enable row level security;
alter table public.payments enable row level security;
alter table public.receipt_submissions enable row level security;
alter table public.audit_logs enable row level security;

-- Businesses
create policy "business_select_own" on public.businesses
  for select using (id = public.current_business_id());

create policy "business_update_admin" on public.businesses
  for update using (id = public.current_business_id() and public.is_business_admin());

-- Profiles
create policy "profiles_select_same_business" on public.profiles
  for select using (business_id = public.current_business_id() or id = auth.uid());

create policy "profiles_update_admin" on public.profiles
  for update using (business_id = public.current_business_id() and public.is_business_admin());

create policy "profiles_update_own_language" on public.profiles
  for update using (id = auth.uid())
  with check (id = auth.uid());

-- Contacts
create policy "contacts_select" on public.contacts
  for select using (business_id = public.current_business_id());

create policy "contacts_insert" on public.contacts
  for insert with check (business_id = public.current_business_id());

create policy "contacts_update" on public.contacts
  for update using (business_id = public.current_business_id());

create policy "contacts_delete_admin" on public.contacts
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

-- Ledger Entries
create policy "entries_select" on public.ledger_entries
  for select using (business_id = public.current_business_id());

create policy "entries_insert" on public.ledger_entries
  for insert with check (business_id = public.current_business_id());

create policy "entries_delete_admin" on public.ledger_entries
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

-- Payments
create policy "payments_select" on public.payments
  for select using (business_id = public.current_business_id());

create policy "payments_insert" on public.payments
  for insert with check (business_id = public.current_business_id());

create policy "payments_update_business" on public.payments
  for update using (business_id = public.current_business_id());

create policy "payments_delete_admin" on public.payments
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

-- Receipt Submissions
create policy "receipts_select" on public.receipt_submissions
  for select using (business_id = public.current_business_id());

create policy "receipts_update" on public.receipt_submissions
  for update using (business_id = public.current_business_id());

-- Audit Logs (read by admins & staff, append via RPC/service)
create policy "audit_select" on public.audit_logs
  for select using (business_id = public.current_business_id());

-- -----------------------------------------------------------------------------
-- 4. Atomic Server-Side RPCs (Enforce Multi-Admin & Employee ETB Limit)
-- -----------------------------------------------------------------------------

-- Bootstrap a new business & make the signed-in user its first Admin
create or replace function public.bootstrap_business(
  p_business_name text,
  p_full_name text,
  p_language text default 'en'
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_business_id uuid;
begin
  if v_user_id is null then
    raise exception 'Not authenticated';
  end if;

  select business_id into v_business_id from public.profiles where id = v_user_id;
  if v_business_id is not null then
    return v_business_id;
  end if;

  insert into public.businesses (name, language)
  values (coalesce(nullif(trim(p_business_name), ''), 'TradeLedger'), case when p_language = 'am' then 'am' else 'en' end)
  returning id into v_business_id;

  insert into public.profiles (id, business_id, full_name, role, language)
  values (v_user_id, v_business_id, coalesce(nullif(trim(p_full_name), ''), 'Owner'), 'admin', case when p_language = 'am' then 'am' else 'en' end);

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (v_business_id, v_user_id, p_full_name, 'business_created', 'business', v_business_id::text, jsonb_build_object('name', p_business_name));

  return v_business_id;
end;
$$;

-- Approve a receipt submission into payments (enforces ETB limit + duplicate check)
create or replace function public.approve_receipt_submission(
  p_submission_id uuid,
  p_actor_id uuid default auth.uid(),
  p_payment_type text default null,
  p_customer_id uuid default null,
  p_importer_id uuid default null,
  p_amount numeric default null,
  p_reference_no text default null,
  p_verification_status text default 'pending',
  p_note text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sub public.receipt_submissions%rowtype;
  v_actor public.profiles%rowtype;
  v_amount numeric;
  v_limit numeric;
  v_ref text;
  v_pay_type text;
  v_payment_id uuid;
  v_has_blocking_flag boolean;
begin
  select * into v_sub from public.receipt_submissions where id = p_submission_id for update;
  if not found then
    raise exception 'Receipt submission not found';
  end if;
  if v_sub.status <> 'pending_review' then
    raise exception 'Receipt already reviewed (%)', v_sub.status;
  end if;

  select * into v_actor from public.profiles where id = p_actor_id and is_active = true;
  if not found or v_actor.business_id <> v_sub.business_id then
    raise exception 'Unauthorized reviewer';
  end if;

  v_amount := coalesce(p_amount, v_sub.amount);
  if v_amount is null or v_amount <= 0 then
    raise exception 'Valid amount is required before approval';
  end if;

  v_ref := upper(trim(coalesce(p_reference_no, v_sub.reference_no, '')));
  v_pay_type := coalesce(p_payment_type, v_sub.suggested_payment_type);
  v_limit := public.effective_approval_limit(v_actor.id);

  select exists (
    select 1 from jsonb_array_elements_text(v_sub.risk_flags) as f(flag)
    where f.flag in ('duplicate_ref', 'duplicate_image', 'receiver_mismatch', 'exceeds_limit')
  ) into v_has_blocking_flag;

  if v_actor.role <> 'admin' then
    if v_amount > v_limit then
      raise exception 'APPROVAL_LIMIT_EXCEEDED: Amount % exceeds your limit %', v_amount, v_limit;
    end if;
    if v_has_blocking_flag then
      raise exception 'ADMIN_REQUIRED: Flagged receipt must be reviewed by an Admin';
    end if;
  end if;

  if v_ref <> '' and exists (
    select 1 from public.payments
    where business_id = v_sub.business_id
      and upper(trim(reference_no)) = v_ref
      and approval_status <> 'rejected'
  ) then
    raise exception 'DUPLICATE_REFERENCE: Reference % already exists', v_ref;
  end if;

  insert into public.payments (
    business_id, type, amount, fee_amount, customer_id, importer_id,
    channel, reference_no, sender_name, receiver_name, receiver_account, paid_at,
    verification_status, approval_status, source,
    receipt_image_path, receipt_sha256, risk_flags, confidence,
    date, note, created_by, approved_by, approved_at
  )
  values (
    v_sub.business_id,
    v_pay_type,
    v_amount,
    coalesce(v_sub.fee_amount, 0),
    case when v_pay_type = 'traderToImporter' then null else coalesce(p_customer_id, v_sub.matched_customer_id) end,
    case when v_pay_type = 'customerToTrader' then null else coalesce(p_importer_id, v_sub.matched_importer_id) end,
    v_sub.channel,
    v_ref,
    v_sub.sender_name,
    v_sub.receiver_name,
    v_sub.receiver_account,
    v_sub.paid_at,
    case when v_pay_type = 'directToImporter' then p_verification_status else 'confirmed' end,
    'approved',
    'telegram',
    v_sub.image_path,
    v_sub.image_sha256,
    v_sub.risk_flags,
    v_sub.confidence,
    coalesce(v_sub.paid_at, now()),
    coalesce(p_note, v_sub.note, ''),
    v_sub.submitted_by,
    v_actor.id,
    now()
  )
  returning id into v_payment_id;

  update public.receipt_submissions
  set status = 'approved',
      reviewed_by = v_actor.id,
      reviewed_at = now(),
      created_payment_id = v_payment_id
  where id = v_sub.id;

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (
    v_sub.business_id,
    v_actor.id,
    v_actor.full_name,
    'receipt_approved',
    'payment',
    v_payment_id::text,
    jsonb_build_object(
      'submission_id', v_sub.id,
      'amount', v_amount,
      'reference_no', v_ref,
      'type', v_pay_type,
      'actor_role', v_actor.role
    )
  );

  return v_payment_id;
end;
$$;

-- Approve a pending manual payment (enforces ETB limit)
create or replace function public.approve_pending_payment(
  p_payment_id uuid,
  p_actor_id uuid default auth.uid()
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_pay public.payments%rowtype;
  v_actor public.profiles%rowtype;
  v_limit numeric;
begin
  select * into v_pay from public.payments where id = p_payment_id for update;
  if not found then
    raise exception 'Payment not found';
  end if;

  select * into v_actor from public.profiles where id = p_actor_id and is_active = true;
  if not found or v_actor.business_id <> v_pay.business_id then
    raise exception 'Unauthorized reviewer';
  end if;

  v_limit := public.effective_approval_limit(v_actor.id);
  if v_actor.role <> 'admin' and v_pay.amount > v_limit then
    raise exception 'APPROVAL_LIMIT_EXCEEDED: Amount % exceeds your limit %', v_pay.amount, v_limit;
  end if;

  update public.payments
  set approval_status = 'approved',
      approved_by = v_actor.id,
      approved_at = now()
  where id = p_payment_id;

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (v_pay.business_id, v_actor.id, v_actor.full_name, 'payment_approved', 'payment', p_payment_id::text, jsonb_build_object('amount', v_pay.amount));
end;
$$;

-- -----------------------------------------------------------------------------
-- 5. Storage Bucket for Receipt Screenshots (Private)
-- -----------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('receipts', 'receipts', false)
on conflict (id) do nothing;

create policy "receipts_bucket_read" on storage.objects
  for select using (
    bucket_id = 'receipts'
    and split_part(name, '/', 1) = public.current_business_id()::text
  );

create policy "receipts_bucket_upload" on storage.objects
  for insert with check (
    bucket_id = 'receipts'
    and split_part(name, '/', 1) = public.current_business_id()::text
  );

-- -----------------------------------------------------------------------------
-- 6. Explicit Role Grants (Required on newer Supabase projects; RLS enforces isolation)
-- -----------------------------------------------------------------------------

grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on all tables in schema public to authenticated, service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;
grant execute on all functions in schema public to authenticated, service_role;

alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated, service_role;
alter default privileges in schema public
  grant usage, select on sequences to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- 7. Enable Realtime Sync
-- -----------------------------------------------------------------------------

alter publication supabase_realtime add table public.profiles;
alter publication supabase_realtime add table public.contacts;
alter publication supabase_realtime add table public.ledger_entries;
alter publication supabase_realtime add table public.payments;
alter publication supabase_realtime add table public.receipt_submissions;
