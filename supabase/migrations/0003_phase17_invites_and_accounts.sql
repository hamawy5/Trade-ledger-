-- TradeLedger Phase 1.7: Team Invite Codes, Multi-Account/Friend Aliases,
-- Editable Receipt Approval & Safe Approved-Receipt Deletion
-- Safe & idempotent: includes 0002_own_accounts.sql guards so you only need to run this file once.

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Columns (idempotent, includes Phase 1.6 own_accounts columns)
-- -----------------------------------------------------------------------------

alter table public.businesses
  add column if not exists own_accounts jsonb not null default '[]'::jsonb;

alter table public.receipt_submissions
  add column if not exists sender_account text not null default '';

alter table public.payments
  add column if not exists sender_account text not null default '';

-- Multiple bank/Telebirr accounts & friend payer aliases per Contact
alter table public.contacts
  add column if not exists alt_accounts jsonb not null default '[]'::jsonb;

-- -----------------------------------------------------------------------------
-- 2. Business Invite / Join Code (for adding Admins & Employees)
-- -----------------------------------------------------------------------------

create or replace function public.generate_invite_code()
returns text
language plpgsql
as $$
declare
  v_chars text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text := '';
  v_i integer;
  v_idx integer;
begin
  loop
    v_code := '';
    for v_i in 1..6 loop
      v_idx := 1 + floor(random() * length(v_chars))::integer;
      v_code := v_code || substr(v_chars, v_idx, 1);
    end loop;
    exit when not exists (
      select 1 from public.businesses where invite_code = v_code
    );
  end loop;
  return v_code;
end;
$$;

alter table public.businesses
  add column if not exists invite_code text;

-- Backfill any existing businesses without an invite code
update public.businesses
set invite_code = public.generate_invite_code()
where invite_code is null or trim(invite_code) = '';

alter table public.businesses
  alter column invite_code set default public.generate_invite_code();

create unique index if not exists idx_businesses_invite_code
  on public.businesses (upper(trim(invite_code)))
  where invite_code is not null and trim(invite_code) <> '';

-- Join an existing business as Employee using the Admin's 6-char Join Code.
-- Once joined, any Admin can promote them to Admin or adjust their ETB limit & Telegram ID.
create or replace function public.join_business_by_code(
  p_invite_code text,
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
  v_existing_biz uuid;
  v_target_biz uuid;
  v_clean_code text := upper(trim(coalesce(p_invite_code, '')));
  v_clean_name text := coalesce(nullif(trim(p_full_name), ''), 'Team Member');
  v_lang text := case when p_language = 'am' then 'am' else 'en' end;
begin
  if v_user_id is null then
    raise exception 'Not authenticated';
  end if;

  select business_id into v_existing_biz from public.profiles where id = v_user_id;
  if v_existing_biz is not null then
    return v_existing_biz;
  end if;

  if v_clean_code = '' then
    raise exception 'INVALID_INVITE_CODE: Please enter a Join Code';
  end if;

  select id into v_target_biz
  from public.businesses
  where upper(trim(invite_code)) = v_clean_code
  limit 1;

  if v_target_biz is null then
    raise exception 'INVALID_INVITE_CODE: Join Code not found';
  end if;

  insert into public.profiles (id, business_id, full_name, role, language)
  values (v_user_id, v_target_biz, v_clean_name, 'employee', v_lang);

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (
    v_target_biz,
    v_user_id,
    v_clean_name,
    'member_joined',
    'profile',
    v_user_id::text,
    jsonb_build_object('via', 'invite_code')
  );

  return v_target_biz;
end;
$$;

-- Rotate the business Join Code (Admin only)
create or replace function public.regenerate_invite_code()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_biz_id uuid := public.current_business_id();
  v_new_code text;
begin
  if v_biz_id is null or not public.is_business_admin() then
    raise exception 'ADMIN_REQUIRED: Only an Admin can regenerate the Join Code';
  end if;

  v_new_code := public.generate_invite_code();

  update public.businesses
  set invite_code = v_new_code
  where id = v_biz_id;

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (
    v_biz_id,
    auth.uid(),
    coalesce((select full_name from public.profiles where id = auth.uid()), 'Admin'),
    'invite_code_rotated',
    'business',
    v_biz_id::text,
    '{}'::jsonb
  );

  return v_new_code;
end;
$$;

-- -----------------------------------------------------------------------------
-- 3. Update approve_receipt_submission to accept editable Channel / Sender / Receiver
--    (Keeps backward compatibility with existing Telegram webhook calls)
-- -----------------------------------------------------------------------------

create or replace function public.approve_receipt_submission(
  p_submission_id uuid,
  p_actor_id uuid default auth.uid(),
  p_payment_type text default null,
  p_customer_id uuid default null,
  p_importer_id uuid default null,
  p_amount numeric default null,
  p_reference_no text default null,
  p_verification_status text default 'pending',
  p_note text default null,
  p_channel text default null,
  p_sender_name text default null,
  p_receiver_name text default null,
  p_receiver_account text default null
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
  v_channel text;
  v_sender text;
  v_receiver text;
  v_receiver_acc text;
  v_customer_id uuid;
  v_importer_id uuid;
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
  v_pay_type := coalesce(nullif(trim(p_payment_type), ''), v_sub.suggested_payment_type);
  if v_pay_type not in ('directToImporter', 'customerToTrader', 'traderToImporter') then
    v_pay_type := v_sub.suggested_payment_type;
  end if;

  v_channel := lower(coalesce(nullif(trim(p_channel), ''), v_sub.channel));
  if v_channel not in ('cbe', 'telebirr', 'awash', 'abyssinia', 'cash', 'other') then
    v_channel := v_sub.channel;
  end if;

  v_sender := coalesce(p_sender_name, v_sub.sender_name, '');
  v_receiver := coalesce(p_receiver_name, v_sub.receiver_name, '');
  v_receiver_acc := coalesce(p_receiver_account, v_sub.receiver_account, '');

  v_customer_id := case when v_pay_type = 'traderToImporter' then null else coalesce(p_customer_id, v_sub.matched_customer_id) end;
  v_importer_id := case when v_pay_type = 'customerToTrader' then null else coalesce(p_importer_id, v_sub.matched_importer_id) end;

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
    channel, reference_no, sender_name, sender_account, receiver_name, receiver_account, paid_at,
    verification_status, approval_status, source,
    receipt_image_path, receipt_sha256, risk_flags, confidence,
    date, note, created_by, approved_by, approved_at
  )
  values (
    v_sub.business_id,
    v_pay_type,
    v_amount,
    coalesce(v_sub.fee_amount, 0),
    v_customer_id,
    v_importer_id,
    v_channel,
    v_ref,
    v_sender,
    coalesce(v_sub.sender_account, ''),
    v_receiver,
    v_receiver_acc,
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
      suggested_payment_type = v_pay_type,
      channel = v_channel,
      matched_customer_id = v_customer_id,
      matched_importer_id = v_importer_id,
      sender_name = v_sender,
      receiver_name = v_receiver,
      receiver_account = v_receiver_acc,
      amount = v_amount,
      reference_no = v_ref,
      note = coalesce(p_note, v_sub.note, ''),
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
      'channel', v_channel,
      'actor_role', v_actor.role
    )
  );

  return v_payment_id;
end;
$$;

-- -----------------------------------------------------------------------------
-- 4. Atomic Delete for Mistakenly Approved Telegram Receipts (Admin only)
--    Deletes both the linked payment row (freeing duplicate ref check) and the
--    receipt_submissions row (freeing duplicate image check), while auditing.
-- -----------------------------------------------------------------------------

create or replace function public.delete_approved_receipt_payment(
  p_submission_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sub public.receipt_submissions%rowtype;
  v_biz_id uuid := public.current_business_id();
  v_actor_name text;
begin
  if v_biz_id is null or not public.is_business_admin() then
    raise exception 'ADMIN_REQUIRED: Only an Admin can delete a receipt';
  end if;

  select * into v_sub
  from public.receipt_submissions
  where id = p_submission_id and business_id = v_biz_id
  for update;

  if not found then
    raise exception 'Receipt submission not found';
  end if;

  select full_name into v_actor_name from public.profiles where id = auth.uid();

  if v_sub.created_payment_id is not null then
    delete from public.payments
    where id = v_sub.created_payment_id and business_id = v_biz_id;
  end if;

  delete from public.receipt_submissions
  where id = v_sub.id and business_id = v_biz_id;

  insert into public.audit_logs (business_id, actor_id, actor_name, action, entity_type, entity_id, details)
  values (
    v_biz_id,
    auth.uid(),
    coalesce(v_actor_name, 'Admin'),
    'receipt_deleted',
    'receipt_submission',
    v_sub.id::text,
    jsonb_build_object(
      'deleted_payment_id', v_sub.created_payment_id,
      'amount', v_sub.amount,
      'reference_no', v_sub.reference_no,
      'previous_status', v_sub.status
    )
  );
end;
$$;

-- Allow Admins to delete receipt_submissions directly (e.g. cleaning up test/rejected receipts)
drop policy if exists "receipts_delete_admin" on public.receipt_submissions;
create policy "receipts_delete_admin" on public.receipt_submissions
  for delete using (business_id = public.current_business_id() and public.is_business_admin());

-- -----------------------------------------------------------------------------
-- 5. Explicit Role Grants (required on newer Supabase projects)
-- -----------------------------------------------------------------------------

grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on all tables in schema public to authenticated, service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;
grant execute on all functions in schema public to authenticated, service_role;
