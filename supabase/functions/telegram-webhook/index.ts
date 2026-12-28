// Supabase Edge Function: telegram-webhook
// Receives payment screenshots forwarded to the TradeLedger Telegram Bot,
// extracts structured fields via Gemini Vision, runs anti-fake/duplicate checks,
// stores the receipt in Supabase Storage, and replies in EN / አማርኛ with
// inline Approve / Reject buttons enforcing employee ETB approval limits.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const TELEGRAM_BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN")!;
const TELEGRAM_WEBHOOK_SECRET = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;
const GEMINI_MODEL = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.8-flash";

const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);

interface ProfileRow {
  id: string;
  business_id: string;
  full_name: string;
  role: "admin" | "employee";
  approval_limit_etb: number | null;
  telegram_user_id: number;
  language: "en" | "am";
  is_active: boolean;
}

interface OwnAccount {
  id?: string;
  label?: string;
  channel?: string;
  accountNumber?: string;
  holderName?: string;
}

interface ExtractedReceipt {
  sender_name: string;
  sender_account: string;
  receiver_name: string;
  receiver_account: string;
  amount: number | null;
  fee_amount: number;
  paid_at: string | null;
  channel: "cbe" | "telebirr" | "awash" | "abyssinia" | "cash" | "other";
  reference_no: string;
  note: string;
  confidence: number;
  visual_warnings: string[];
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("OK", { status: 200 });
  }

  if (TELEGRAM_WEBHOOK_SECRET) {
    const headerSecret = req.headers.get("x-telegram-bot-api-secret-token");
    if (headerSecret !== TELEGRAM_WEBHOOK_SECRET) {
      return new Response("Unauthorized", { status: 401 });
    }
  }

  let replyChatId: number | null = null;
  let replyIsAm = false;

  try {
    const update = await req.json();

    if (update.callback_query) {
      await handleCallback(update.callback_query);
      return new Response("OK", { status: 200 });
    }

    const msg = update.message;
    if (!msg) return new Response("OK", { status: 200 });

    const chatId: number = msg.chat.id;
    replyChatId = chatId;
    const tgUserId: number = msg.from?.id;
    const text: string = (msg.text ?? "").trim();

    const profile = await findProfileByTelegram(tgUserId);

    // Unlinked Telegram user — reply with their ID so an Admin can link them
    if (!profile) {
      await sendTelegramMessage(
        chatId,
        `👋 Welcome to <b>TradeLedger Bot</b> / እንኳን ወደ ትሬድሌጀር ቦት በደህና መጡ!\n\n` +
          `Your Telegram ID is: <code>${tgUserId}</code>\n` +
          `Ask your Admin to link this ID inside <b>Settings → Team & Approvals</b>.\n` +
          `አስተዳዳሪዎ ይህን መለያ በቅንብሮች → ቡድን እና ማረጋገጫዎች እንዲያገናኙት ይጠይቁ።`,
      );
      return new Response("OK", { status: 200 });
    }

    const isAm = profile.language === "am";
    replyIsAm = isAm;

    if (text.startsWith("/lang")) {
      const nextLang = text.toLowerCase().includes("am") ? "am" : "en";
      await supabase
        .from("profiles")
        .update({ language: nextLang })
        .eq("id", profile.id);
      await sendTelegramMessage(
        chatId,
        nextLang === "am"
          ? "✅ የቦት ቋንቋ ወደ <b>አማርኛ</b> ተቀይሯል።"
          : "✅ Bot language switched to <b>English</b>.",
      );
      return new Response("OK", { status: 200 });
    }

    if (text.startsWith("/start") || text.startsWith("/help")) {
      await sendTelegramMessage(
        chatId,
        isAm
          ? `🧾 <b>ትሬድሌጀር የደረሰኝ መርማሪ</b>\n\nየክፍያ ስክሪንሾት (CBE, Telebirr, Awash, Abyssinia) ወደዚህ ይላኩ።\n\n• ቦቱ ላኪ፣ ተቀባይ፣ መጠን፣ ቀን/ሰዓት እና ማጣቀሻ ቁጥር ያነባል።\n• ተደጋጋሚ ወይም አጠራጣሪ ደረሰኞችን ይጠቁማል።\n• ቋንቋ ለመቀየር: <code>/lang en</code> ወይም <code>/lang am</code>`
          : `🧾 <b>TradeLedger Receipt Verifier</b>\n\nForward any payment screenshot (CBE, Telebirr, Awash, Abyssinia) here.\n\n• Extracts sender, receiver, amount, date/time & reference ID.\n• Flags duplicates, account mismatches & suspicious edits.\n• Switch language: <code>/lang en</code> or <code>/lang am</code>`,
      );
      return new Response("OK", { status: 200 });
    }

    // Handle photo or image document
    const fileId = extractImageFileId(msg);
    if (!fileId) {
      await sendTelegramMessage(
        chatId,
        isAm
          ? "እባክዎ የክፍያ ደረሰኝ ፎቶ/ስክሪንሾት ይላኩ።"
          : "Please forward a payment receipt photo or screenshot.",
      );
      return new Response("OK", { status: 200 });
    }

    await sendTelegramMessage(
      chatId,
      isAm ? "⏳ ደረሰኙን እያነበብኩ ነው..." : "⏳ Reading & checking receipt...",
    );

    const { bytes, mimeType } = await downloadTelegramFile(fileId);
    const sha256 = await computeSha256Hex(bytes);

    // Upload private receipt image to Supabase Storage (ensure bucket exists on errors)
    const ext = mimeType.includes("png") ? "png" : "jpg";
    const imagePath = `${profile.business_id}/${Date.now()}_${msg.message_id}.${ext}`;
    const { error: uploadError } = await supabase.storage
      .from("receipts")
      .upload(imagePath, bytes, { contentType: mimeType, upsert: false });
    if (uploadError) {
      throw new Error(`Storage upload failed: ${uploadError.message}`);
    }

    // Extract fields with Gemini Vision
    const extracted = await extractReceiptWithGemini(bytes, mimeType);
    const normalizedRef = (extracted.reference_no ?? "").trim().toUpperCase();

    // Load business limit + own accounts + contacts (including alt_accounts if migrated)
    const { data: business } = await supabase
      .from("businesses")
      .select("*")
      .eq("id", profile.business_id)
      .single();

    let contacts: Array<{
      id: string;
      name: string;
      role: string;
      phone: string;
      bank_info: string;
      alt_accounts?: OwnAccount[];
    }> = [];
    const { data: contactsWithAlt, error: contactsErr } = await supabase
      .from("contacts")
      .select("id, name, role, phone, bank_info, alt_accounts")
      .eq("business_id", profile.business_id);
    if (contactsErr && contactsErr.message.includes("alt_accounts")) {
      const { data: basicContacts } = await supabase
        .from("contacts")
        .select("id, name, role, phone, bank_info")
        .eq("business_id", profile.business_id);
      contacts = basicContacts ?? [];
    } else {
      contacts = contactsWithAlt ?? [];
    }

    const ownAccounts = Array.isArray(business?.own_accounts)
      ? (business.own_accounts as OwnAccount[])
      : [];

    const effectiveLimit =
      profile.role === "admin"
        ? Number.MAX_SAFE_INTEGER
        : Number(
          profile.approval_limit_etb ??
            business?.default_employee_approval_limit ??
            0,
        );

    const riskFlags: string[] = [...(extracted.visual_warnings ?? [])];

    // 1. Duplicate reference check
    let duplicatePaymentId: string | null = null;
    if (normalizedRef) {
      const { data: dupPay } = await supabase
        .from("payments")
        .select("id")
        .eq("business_id", profile.business_id)
        .ilike("reference_no", normalizedRef)
        .neq("approval_status", "rejected")
        .limit(1);
      if (dupPay && dupPay.length > 0) {
        riskFlags.push("duplicate_ref");
        duplicatePaymentId = dupPay[0].id;
      }
    }

    // 2. Duplicate image hash check
    const { data: dupImg } = await supabase
      .from("receipt_submissions")
      .select("id")
      .eq("business_id", profile.business_id)
      .eq("image_sha256", sha256)
      .neq("status", "rejected")
      .limit(1);
    if (dupImg && dupImg.length > 0) {
      riskFlags.push("duplicate_image");
    }

    // 3. Date checks (stale > 24h or future)
    if (extracted.paid_at) {
      const paidDate = new Date(extracted.paid_at);
      if (!Number.isNaN(paidDate.getTime())) {
        const ageHours = (Date.now() - paidDate.getTime()) / 3600000;
        if (ageHours > 24) riskFlags.push("old_receipt");
        if (ageHours < -1) riskFlags.push("future_timestamp");
      }
    } else {
      riskFlags.push("missing_timestamp");
    }

    // 4. Match Own Accounts + Customer & Importer (checks bank_info AND alt_accounts)
    const contactList = contacts;
    const receiverOwnMatch = findOwnAccountMatch(
      ownAccounts,
      extracted.receiver_name,
      extracted.receiver_account,
    );
    const senderOwnMatch = findOwnAccountMatch(
      ownAccounts,
      extracted.sender_name,
      extracted.sender_account,
    );
    const matchedCustomer = findBestContact(
      contactList.filter((c) => c.role === "customer" || c.role === "both"),
      extracted.sender_name,
      extracted.sender_account,
    );
    const matchedImporter = findBestContact(
      contactList.filter((c) => c.role === "importer" || c.role === "both"),
      extracted.receiver_name,
      extracted.receiver_account,
    );

    let suggestedPaymentType:
      | "directToImporter"
      | "customerToTrader"
      | "traderToImporter" = "customerToTrader";

    if (receiverOwnMatch) {
      suggestedPaymentType = "customerToTrader";
    } else if (senderOwnMatch) {
      suggestedPaymentType = "traderToImporter";
    } else if (matchedImporter) {
      suggestedPaymentType = "directToImporter";
    } else {
      riskFlags.push("check_direction");
      if (
        extracted.receiver_account &&
        contactList.some((c) =>
          (c.role === "importer" || c.role === "both") &&
          (c.bank_info || (Array.isArray(c.alt_accounts) && c.alt_accounts.length > 0))
        )
      ) {
        riskFlags.push("receiver_mismatch");
      }
    }

    const amount = extracted.amount ?? 0;
    const exceedsLimit = profile.role !== "admin" && amount > effectiveLimit;
    if (exceedsLimit) riskFlags.push("exceeds_limit");

    const hasBlockingFlag = riskFlags.some((f) =>
      ["duplicate_ref", "duplicate_image", "receiver_mismatch", "exceeds_limit"]
        .includes(f)
    );
    const requiresAdmin = hasBlockingFlag;

    const { data: submission, error: insertError } = await supabase
      .from("receipt_submissions")
      .insert({
        business_id: profile.business_id,
        telegram_chat_id: chatId,
        telegram_message_id: msg.message_id,
        telegram_user_id: tgUserId,
        submitted_by: profile.id,
        image_path: imagePath,
        image_sha256: sha256,
        extracted_json: extracted,
        sender_name: extracted.sender_name ?? "",
        receiver_name: extracted.receiver_name ?? "",
        receiver_account: extracted.receiver_account ?? "",
        amount: extracted.amount,
        fee_amount: extracted.fee_amount ?? 0,
        paid_at: extracted.paid_at,
        channel: extracted.channel ?? "other",
        reference_no: normalizedRef,
        note: extracted.note || (msg.caption ?? ""),
        suggested_payment_type: suggestedPaymentType,
        matched_customer_id: matchedCustomer?.id ?? null,
        matched_importer_id: matchedImporter?.id ?? null,
        duplicate_of_payment_id: duplicatePaymentId,
        risk_flags: Array.from(new Set(riskFlags)),
        confidence: extracted.confidence ?? 0.5,
        requires_admin: requiresAdmin,
        language: profile.language,
        status: "pending_review",
      })
      .select()
      .single();

    if (insertError) {
      throw new Error(`DB insert failed: ${insertError.message}`);
    }

    const summary = formatReviewMessage({
      extracted,
      normalizedRef,
      suggestedPaymentType,
      matchedCustomerName: matchedCustomer?.name,
      matchedImporterName: matchedImporter?.name,
      matchedOwnLabel: receiverOwnMatch?.label ?? senderOwnMatch?.label,
      riskFlags: Array.from(new Set(riskFlags)),
      requiresAdmin,
      isAm,
    });

    const buttons = requiresAdmin && profile.role !== "admin"
      ? [[
        {
          text: isAm ? "❌ ሰርዝ / ውድቅ አድርግ" : "❌ Reject",
          callback_data: `reject:${submission.id}`,
        },
      ]]
      : [[
        {
          text: isAm ? "✅ አረጋግጥና መዝግብ" : "✅ Approve",
          callback_data: `approve:${submission.id}`,
        },
        {
          text: isAm ? "❌ ውድቅ አድርግ" : "❌ Reject",
          callback_data: `reject:${submission.id}`,
        },
      ]];

    await sendTelegramMessage(chatId, summary, { inline_keyboard: buttons });
    return new Response("OK", { status: 200 });
  } catch (err) {
    console.error("telegram-webhook error:", err);
    if (replyChatId !== null) {
      const msgText = err instanceof Error ? err.message : String(err);
      const shortErr = msgText.length > 260
        ? `${msgText.slice(0, 260)}...`
        : msgText;
      await sendTelegramMessage(
        replyChatId,
        replyIsAm
          ? `⚠️ ደረሰኙን ማንበብ አልተቻለም:\n<code>${shortErr}</code>`
          : `⚠️ Could not read receipt:\n<code>${shortErr}</code>`,
      ).catch(() => {});
    }
    return new Response("Error handled", { status: 200 });
  }
});

async function handleCallback(cb: Record<string, unknown>) {
  const cbId = String(cb.id);
  const data = String(cb.data ?? "");
  const from = cb.from as Record<string, unknown>;
  const tgUserId = Number(from.id);
  const msg = cb.message as Record<string, unknown>;
  const chatId = Number((msg.chat as Record<string, unknown>).id);
  const messageId = Number(msg.message_id);

  const profile = await findProfileByTelegram(tgUserId);
  if (!profile) {
    await answerCallback(cbId, "Account not linked.");
    return;
  }
  const isAm = profile.language === "am";

  const [action, submissionId] = data.split(":");
  if (!submissionId || (action !== "approve" && action !== "reject")) {
    await answerCallback(cbId, "Invalid action.");
    return;
  }

  if (action === "reject") {
    await supabase
      .from("receipt_submissions")
      .update({
        status: "rejected",
        reviewed_by: profile.id,
        reviewed_at: new Date().toISOString(),
      })
      .eq("id", submissionId)
      .eq("business_id", profile.business_id)
      .eq("status", "pending_review");

    await answerCallback(cbId, isAm ? "ውድቅ ተደርጓል" : "Rejected");
    await editTelegramButtons(
      chatId,
      messageId,
      isAm
        ? `\n\n❌ <b>ውድቅ ተደርጓል</b> (${profile.full_name})`
        : `\n\n❌ <b>Rejected</b> by ${profile.full_name}`,
    );
    return;
  }

  const { error } = await supabase.rpc("approve_receipt_submission", {
    p_submission_id: submissionId,
    p_actor_id: profile.id,
    p_verification_status: "pending",
  });

  if (error) {
    const errMsg = error.message.includes("APPROVAL_LIMIT_EXCEEDED")
      ? (isAm
        ? "መጠኑ ከእርስዎ የማረጋገጫ ገደብ በላይ ነው። አስተዳዳሪ ማረጋገጥ አለበት።"
        : "Amount exceeds your approval limit. An Admin must approve.")
      : error.message.includes("ADMIN_REQUIRED")
      ? (isAm
        ? "አጠራጣሪ/ተደጋጋሚ ደረሰኝ ነው። አስተዳዳሪ መመርመር አለበት።"
        : "Flagged receipt requires Admin review.")
      : error.message.includes("DUPLICATE_REFERENCE")
      ? (isAm
        ? "ይህ የማጣቀሻ ቁጥር ቀደም ብሎ ተመዝግቧል!"
        : "This reference number already exists!")
      : error.message;
    await answerCallback(cbId, errMsg, true);
    return;
  }

  await answerCallback(cbId, isAm ? "ተመዝግቧል!" : "Approved & saved!");
  await editTelegramButtons(
    chatId,
    messageId,
    isAm
      ? `\n\n✅ <b>ጸድቆ ወደ ትሬድሌጀር ተመዝግቧል</b> (${profile.full_name})`
      : `\n\n✅ <b>Approved & Recorded</b> by ${profile.full_name}`,
  );
}

async function findProfileByTelegram(tgUserId: number): Promise<ProfileRow | null> {
  const { data, error } = await supabase
    .from("profiles")
    .select("*")
    .eq("telegram_user_id", tgUserId)
    .eq("is_active", true)
    .limit(1);
  if (error) {
    console.error("findProfileByTelegram error:", error);
  }
  return data && data.length > 0 ? (data[0] as ProfileRow) : null;
}

function extractImageFileId(msg: Record<string, unknown>): string | null {
  const photos = msg.photo as Array<{ file_id: string }> | undefined;
  if (photos && photos.length > 0) {
    return photos[photos.length - 1].file_id;
  }
  const doc = msg.document as { file_id: string; mime_type?: string } | undefined;
  if (doc && (doc.mime_type ?? "").startsWith("image/")) {
    return doc.file_id;
  }
  return null;
}

async function downloadTelegramFile(
  fileId: string,
): Promise<{ bytes: Uint8Array; mimeType: string }> {
  const metaRes = await fetch(
    `https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getFile?file_id=${fileId}`,
  );
  const metaJson = await metaRes.json();
  const filePath = metaJson.result.file_path as string;
  const mimeType = filePath.endsWith(".png") ? "image/png" : "image/jpeg";
  const fileRes = await fetch(
    `https://api.telegram.org/file/bot${TELEGRAM_BOT_TOKEN}/${filePath}`,
  );
  const buf = new Uint8Array(await fileRes.arrayBuffer());
  return { bytes: buf, mimeType };
}

async function computeSha256Hex(bytes: Uint8Array): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function uint8ToBase64(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

async function extractReceiptWithGemini(
  bytes: Uint8Array,
  mimeType: string,
): Promise<ExtractedReceipt> {
  const prompt = `You are a payment receipt analyzer for Ethiopian bank & mobile money transfers (CBE, Telebirr, Awash, Abyssinia, etc.).
Read the screenshot carefully and return ONLY valid JSON matching this exact schema:
{
  "sender_name": "string or empty",
  "sender_account": "string or empty (sender account or phone number)",
  "receiver_name": "string or empty",
  "receiver_account": "string or empty (account or phone number)",
  "amount": number or null,
  "fee_amount": number (0 if absent),
  "paid_at": "ISO 8601 timestamp with offset if visible, else null",
  "channel": "cbe" | "telebirr" | "awash" | "abyssinia" | "cash" | "other",
  "reference_no": "exact transaction/reference ID, or empty",
  "note": "payment reason/remark if visible, else empty",
  "confidence": number between 0 and 1,
  "visual_warnings": ["array of short codes if suspicious: edited_font, cropped_reference, blurry_amount, missing_header"]
}`;

  const modelsToTry = Array.from(new Set([
    GEMINI_MODEL,
    "gemini-3.6-flash",
    "gemini-3.5-flash-lite",
    "gemini-3.8-flash",
  ]));

  let json: Record<string, unknown> | null = null;
  let lastError = "";

  for (const model of modelsToTry) {
    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                { text: prompt },
                {
                  inline_data: {
                    mime_type: mimeType,
                    data: uint8ToBase64(bytes),
                  },
                },
              ],
            },
          ],
          generationConfig: {
            response_mime_type: "application/json",
          },
        }),
      },
    );

    const body = await res.json().catch(() => ({})) as Record<string, unknown>;
    if (res.ok) {
      json = body;
      break;
    }
    const errObj = body?.error as { message?: string } | undefined;
    lastError = `Gemini (${model}) HTTP ${res.status}: ${errObj?.message ?? "unknown error"}`;
    console.error(lastError);
    // Fall back to the next active model on retired (404), rate-limited (429), or overloaded (503) responses
    if (res.status !== 404 && res.status !== 429 && res.status !== 503) break;
  }

  if (!json) {
    throw new Error(lastError || "Gemini API failed");
  }

  const candidates = json.candidates as Array<{
    content?: { parts?: Array<{ text?: string }> };
  }> | undefined;
  const rawText = candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";
  const cleaned = rawText
    .replace(/^```json\s*/i, "")
    .replace(/```\s*$/, "")
    .trim();

  let parsed: Record<string, unknown> = {};
  try {
    parsed = JSON.parse(cleaned) as Record<string, unknown>;
  } catch {
    return {
      sender_name: "",
      sender_account: "",
      receiver_name: "",
      receiver_account: "",
      amount: null,
      fee_amount: 0,
      paid_at: null,
      channel: "other",
      reference_no: "",
      note: "",
      confidence: 0.2,
      visual_warnings: ["parse_error"],
    };
  }

  const normalizeAmount = (val: unknown): number | null => {
    if (typeof val === "number" && Number.isFinite(val)) return val;
    if (typeof val === "string") {
      const num = Number(val.replace(/[^0-9.-]/g, ""));
      return Number.isFinite(num) && num > 0 ? num : null;
    }
    return null;
  };

  const normalizeChannel = (val: unknown): ExtractedReceipt["channel"] => {
    const s = String(val ?? "").toLowerCase();
    if (s.includes("cbe") || s.includes("commercial")) return "cbe";
    if (s.includes("telebirr") || s.includes("ethio")) return "telebirr";
    if (s.includes("awash")) return "awash";
    if (s.includes("abyssinia") || s.includes("boa")) return "abyssinia";
    if (s.includes("cash")) return "cash";
    return "other";
  };

  const normalizeDate = (val: unknown): string | null => {
    if (!val || typeof val !== "string" || val === "null") return null;
    const candidate = val.includes("T") ? val : val.replace(" ", "T");
    const d = new Date(candidate);
    if (Number.isNaN(d.getTime())) return null;
    return d.toISOString();
  };

  const confRaw = Number(parsed.confidence);
  const confidence = Number.isFinite(confRaw)
    ? Math.max(0, Math.min(1, confRaw))
    : 0.5;

  return {
    sender_name: String(parsed.sender_name ?? ""),
    sender_account: String(parsed.sender_account ?? ""),
    receiver_name: String(parsed.receiver_name ?? ""),
    receiver_account: String(parsed.receiver_account ?? ""),
    amount: normalizeAmount(parsed.amount),
    fee_amount: normalizeAmount(parsed.fee_amount) ?? 0,
    paid_at: normalizeDate(parsed.paid_at),
    channel: normalizeChannel(parsed.channel),
    reference_no: String(parsed.reference_no ?? ""),
    note: String(parsed.note ?? ""),
    confidence,
    visual_warnings: Array.isArray(parsed.visual_warnings)
      ? parsed.visual_warnings.map((x) => String(x))
      : [],
  };
}

function findBestContact(
  contacts: Array<{
    id: string;
    name: string;
    phone: string;
    bank_info: string;
    alt_accounts?: OwnAccount[];
  }>,
  name: string | undefined | null,
  account: string | undefined | null,
) {
  const safeName = String(name ?? "").toLowerCase();
  const safeDigits = String(account ?? "").replace(/[^0-9]/g, "");
  if (!safeName.trim() && !safeDigits) return null;

  let best: (typeof contacts)[number] | null = null;
  let bestScore = 0;

  for (const c of contacts) {
    let score = 0;

    // 1. Primary bank_info digits match (last 6)
    const bankDigits = String(c.bank_info ?? "").replace(/[^0-9]/g, "");
    if (bankDigits.length >= 6 && safeDigits.length >= 6) {
      if (safeDigits.endsWith(bankDigits.slice(-6)) || bankDigits.endsWith(safeDigits.slice(-6))) {
        score = 100;
      }
    }

    // 2. Extra accounts / friend payer aliases (alt_accounts)
    if (Array.isArray(c.alt_accounts)) {
      for (const acc of c.alt_accounts) {
        const accDigits = String(acc.accountNumber ?? "").replace(/[^0-9]/g, "");
        if (accDigits.length >= 6 && safeDigits.length >= 6) {
          if (safeDigits.endsWith(accDigits.slice(-6)) || accDigits.endsWith(safeDigits.slice(-6))) {
            if (score < 100) score = 100;
          }
        }
        const holderTokens = String(acc.holderName ?? "")
          .toLowerCase()
          .split(/\s+/)
          .filter((t) => t.length >= 3);
        if (holderTokens.length > 0 && holderTokens.every((t) => safeName.includes(t))) {
          if (score < 85) score = 85;
        } else if (holderTokens.some((t) => t.length >= 4 && safeName.includes(t))) {
          if (score < 35) score = 35;
        }
        const labelTokens = String(acc.label ?? "")
          .toLowerCase()
          .split(/\s+/)
          .filter((t) => t.length >= 4);
        if (labelTokens.length > 0 && labelTokens.every((t) => safeName.includes(t))) {
          if (score < 70) score = 70;
        }
      }
    }

    // 3. Contact primary name tokens
    const nameTokens = String(c.name ?? "")
      .toLowerCase()
      .split(/\s+/)
      .filter((t) => t.length >= 3);
    if (nameTokens.length > 0 && nameTokens.every((t) => safeName.includes(t))) {
      if (score < 80) score = 80;
    } else if (nameTokens.some((t) => t.length >= 3 && safeName.includes(t))) {
      if (score < 20) score = 20;
    }

    if (score > bestScore) {
      bestScore = score;
      best = c;
    }
  }

  return bestScore >= 20 ? best : null;
}

function findOwnAccountMatch(
  ownAccounts: OwnAccount[],
  name: string | undefined | null,
  account: string | undefined | null,
): OwnAccount | null {
  const safeDigits = String(account ?? "").replace(/[^0-9]/g, "");
  const safeName = String(name ?? "").toLowerCase();
  for (const acc of ownAccounts) {
    const accDigits = String(acc.accountNumber ?? "").replace(/[^0-9]/g, "");
    if (accDigits.length >= 6 && safeDigits.length >= 6) {
      if (safeDigits.endsWith(accDigits.slice(-6)) || accDigits.endsWith(safeDigits.slice(-6))) {
        return acc;
      }
    }
    const holderTokens = String(acc.holderName ?? "")
      .toLowerCase()
      .split(/\s+/)
      .filter((t) => t.length >= 3);
    if (holderTokens.length > 0 && holderTokens.every((t) => safeName.includes(t))) {
      return acc;
    }
  }
  return null;
}

function formatReviewMessage(args: {
  extracted: ExtractedReceipt;
  normalizedRef: string;
  suggestedPaymentType: "directToImporter" | "customerToTrader" | "traderToImporter";
  matchedCustomerName?: string;
  matchedImporterName?: string;
  matchedOwnLabel?: string;
  riskFlags: string[];
  requiresAdmin: boolean;
  isAm: boolean;
}): string {
  const {
    extracted,
    normalizedRef,
    suggestedPaymentType,
    matchedCustomerName,
    matchedImporterName,
    matchedOwnLabel,
    riskFlags,
    requiresAdmin,
    isAm,
  } = args;
  const amountText = extracted.amount != null
    ? `${extracted.amount.toLocaleString("en-US")} ETB`
    : (isAm ? "አልተነበበም" : "Not detected");

  const typeLabel = isAm
    ? (suggestedPaymentType === "customerToTrader"
      ? "በቀጥታ የተቀበልኩት (Paid to Me)"
      : suggestedPaymentType === "traderToImporter"
      ? "ለአስመጪ የከፈልኩት (I Paid)"
      : "ቀጥታ ለአስመጪ (Direct Transfer)")
    : (suggestedPaymentType === "customerToTrader"
      ? "Paid to Me (+ Cash)"
      : suggestedPaymentType === "traderToImporter"
      ? "I Paid Importer (− Cash)"
      : "Direct to Importer (0 Cash)");

  const ownTag = matchedOwnLabel ? ` (★ ${matchedOwnLabel})` : "";
  const senderLabel = `${extracted.sender_name || "—"}${extracted.sender_account ? ` ${extracted.sender_account}` : ""}${suggestedPaymentType === "traderToImporter" ? ownTag : (matchedCustomerName ? ` (✓ ${matchedCustomerName})` : "")}`;
  const receiverLabel = `${extracted.receiver_name || "—"}${extracted.receiver_account ? ` ${extracted.receiver_account}` : ""}${suggestedPaymentType === "customerToTrader" ? ownTag : (matchedImporterName ? ` (✓ ${matchedImporterName})` : "")}`;

  const lines = isAm
    ? [
      "🧾 <b>የደረሰኝ ንባብ ውጤት</b>",
      `• <b>አይነት:</b> ${typeLabel}`,
      `• <b>ላኪ:</b> ${senderLabel}`,
      `• <b>ተቀባይ:</b> ${receiverLabel}`,
      `• <b>መጠን:</b> <b>${amountText}</b>`,
      `• <b>መንገድ:</b> ${extracted.channel.toUpperCase()}`,
      `• <b>ቀን/ሰዓት:</b> ${extracted.paid_at || "—"}`,
      `• <b>ማጣቀሻ ቁጥር:</b> <code>${normalizedRef || "—"}</code>`,
    ]
    : [
      "🧾 <b>Receipt Extracted</b>",
      `• <b>Type:</b> ${typeLabel}`,
      `• <b>From:</b> ${senderLabel}`,
      `• <b>To:</b> ${receiverLabel}`,
      `• <b>Amount:</b> <b>${amountText}</b>`,
      `• <b>Channel:</b> ${extracted.channel.toUpperCase()}`,
      `• <b>Date/Time:</b> ${extracted.paid_at || "—"}`,
      `• <b>Ref No.:</b> <code>${normalizedRef || "—"}</code>`,
    ];

  if (riskFlags.length > 0) {
    const label = isAm ? "⚠️ <b>ማስጠንቀቂያ:</b>" : "⚠️ <b>Risk Flags:</b>";
    lines.push("", `${label} ${riskFlags.join(", ")}`);
  }

  if (requiresAdmin) {
    lines.push(
      "",
      isAm
        ? "🔒 <b>አስተዳዳሪ (Admin) ማረጋገጫ ያስፈልጋል</b> — ወደ መተግበሪያው ማረጋገጫ ዝርዝር ተልኳል።"
        : "🔒 <b>Admin approval required</b> — queued in the app Approvals tab.",
    );
  }

  return lines.join("\n");
}

async function sendTelegramMessage(
  chatId: number,
  text: string,
  replyMarkup?: Record<string, unknown>,
) {
  await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      chat_id: chatId,
      text,
      parse_mode: "HTML",
      reply_markup: replyMarkup,
    }),
  });
}

async function answerCallback(callbackId: string, text: string, showAlert = false) {
  await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/answerCallbackQuery`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      callback_query_id: callbackId,
      text,
      show_alert: showAlert,
    }),
  });
}

async function editTelegramButtons(chatId: number, messageId: number, appendText: string) {
  await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      chat_id: chatId,
      reply_to_message_id: messageId,
      text: appendText,
      parse_mode: "HTML",
    }),
  });
}
