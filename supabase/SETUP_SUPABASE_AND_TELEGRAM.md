# TradeLedger — Supabase & Telegram Bot Setup Guide

This connects **multiple phones** (Multiple Admins + Employees with ETB approval limits) and the **Telegram Receipt Verifier Bot** (English & አማርኛ).

---

## Step 1: Create a Supabase Project
1. Go to [supabase.com](https://supabase.com) and create a new project (e.g., `trade-ledger`).
2. Wait ~1 minute for it to finish provisioning.
3. Open **SQL Editor → New Query**, paste the full contents of [`supabase/migrations/0001_phase15_schema.sql`](migrations/0001_phase15_schema.sql), and click **Run**.
4. In **Project Settings → API**, copy:
   - **Project URL** (`https://xxxxx.supabase.co`)
   - **anon public key**

---

## Step 2: Create the Telegram Bot
1. Open Telegram and message **`@BotFather`**.
2. Send `/newbot`, give it a name (e.g., `TradeLedger Bot`) and username (e.g., `mytradeledger_bot`).
3. Copy the **Bot Token** that `@BotFather` gives you.

---

## Step 3: Deploy the Telegram Webhook Edge Function
Using the Supabase CLI (on your computer):

```bash
supabase login
supabase link --project-ref <YOUR_PROJECT_REF>

# Set Edge Function secrets (never commit these!)
supabase secrets set \
  TELEGRAM_BOT_TOKEN="<YOUR_TELEGRAM_BOT_TOKEN>" \
  TELEGRAM_WEBHOOK_SECRET="<RANDOM_SECRET_STRING>" \
  GEMINI_API_KEY="<YOUR_GEMINI_API_KEY>"

# Deploy function (no JWT required because Telegram calls it)
supabase functions deploy telegram-webhook --no-verify-jwt
```

Then register the webhook with Telegram:

```bash
curl "https://api.telegram.org/bot<YOUR_TELEGRAM_BOT_TOKEN>/setWebhook" \
  -d "url=https://<YOUR_PROJECT_REF>.supabase.co/functions/v1/telegram-webhook" \
  -d "secret_token=<RANDOM_SECRET_STRING>"
```

---

## Step 4: Run or Build the App Connected to Supabase
Pass your **Project URL** and **anon key** via `--dart-define`:

```bash
flutter run \
  --dart-define=SUPABASE_URL="https://<YOUR_PROJECT_REF>.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="<YOUR_ANON_KEY>"
```

Or add `SUPABASE_URL` and `SUPABASE_ANON_KEY` in GitHub under **Repo Settings → Secrets and variables → Actions** so automatic APK builds & GitHub Pages connect automatically!

---

## Step 5: Link Telegram Users & Configure Approval Limits
1. Any Admin or Employee sends `/start` to your new Telegram bot.
2. The bot replies with their **Telegram User ID**.
3. Open **TradeLedger → Settings → Team & Approvals**:
   - Set the **Default Employee Approval Limit (ETB)**.
   - Link each team member's **Telegram User ID**, role (`Admin` or `Employee`), and optional custom ETB limit.
   - Multiple Admins are supported out of the box!
