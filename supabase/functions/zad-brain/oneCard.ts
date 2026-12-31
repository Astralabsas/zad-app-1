// oneCard.ts — row 4.6: one sentence or parsed receipt that yields 2+ writes becomes ONE confirm card (a "bundle").
// Behind ZAD_ONE_CARD (off by default). No new write path: every line goes through the same runTool -> zad_commit_intent door on «تمام».
import { redactNotificationText } from "./redact.ts";

export const ONE_CARD_FLAG = "ZAD_ONE_CARD";
export const BUNDLE_TOOL = "bundle";

export const MAX_RECEIPT_TOTAL = 1_000_000;
export const MAX_RECEIPT_INVENTORY_ITEMS = 10;
export const MAX_RECEIPT_SHOPPING_ITEMS = 5;
export const MAX_RECEIPT_BUNDLE_LINES = 16;

/** Valid inventory categories accepted by validateAddInventoryItem. */
export const RECEIPT_INVENTORY_CATEGORIES: ReadonlySet<string> = new Set([
  "البقالة", "الخضار", "الفواكه", "اللحوم", "الألبان", "المشروبات", "العناية", "أخرى",
]);

/** Appointment kinds accepted by validateAddAppointment (validators.ts APPOINTMENT_KINDS). */
const VALID_APPOINTMENT_KINDS: ReadonlySet<string> = new Set([
  "work", "errand", "medical", "family", "personal", "other",
]);

/** Receipt types whose line items must NOT auto-fill the home pantry (photoRoute invariant). */
const NON_PANTRY_RECEIPT_TYPES: ReadonlySet<string> = new Set([
  "general", "restaurant", "fuel", "service", "pharmacy",
]);

const BASE64_DATA_URI_RE = /data:[a-z0-9.+-]+\/[a-z0-9.+-]+;base64,[a-z0-9+/=\s]+/gi;
const RAW_BASE64_BLOB_RE = /^[A-Za-z0-9+/=\s]{120,}$/;
const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const ISO_WITH_ZONE_RE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d{1,3})?)?(Z|[+-]\d{2}:\d{2})$/;

/** Writes that may ride in a bundle (money ones are confirm-only anyway; the rest are immediate). */
export const BUNDLEABLE_TOOLS: ReadonlySet<string> = new Set([
  "log_transaction", "add_shopping_item", "add_appointment", "add_inventory_item",
]);

export function oneCardEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get(ONE_CARD_FLAG) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

/** A turn bundles only when it has 2+ bundleable calls. */
export function shouldBundle(enabled: boolean, toolNames: readonly string[]): boolean {
  return enabled && toolNames.filter((n) => BUNDLEABLE_TOOLS.has(n)).length >= 2;
}

export interface BundleLine { tool: string; input: Record<string, unknown>; summary: string }

export interface BundleCard {
  tool: typeof BUNDLE_TOOL;
  input: { items: readonly BundleLine[] };
  summary: string;
}

export function bundleProposal(lines: readonly BundleLine[]): BundleCard {
  return { tool: BUNDLE_TOOL, input: { items: lines }, summary: lines.map((l) => l.summary).join("، و") };
}

export interface ParsedReceiptItem {
  name?: string | null;
  item_name?: string | null;
  quantity?: number | null;
  price?: number | null;
  category?: string | null;
  unit?: string | null;
  /** "inventory" (default for grocery/pantry receipts) or "shopping" (follow-up shopping item). */
  target?: "inventory" | "shopping" | null;
}

export interface ReceiptFollowUpAppointment {
  title?: string | null;
  starts_at?: string | null;
  for_person?: string | null;
  kind?: string | null;
}

export interface ParsedReceiptInput {
  store?: string | null;
  storeName?: string | null;
  merchant?: string | null;
  merchant_name?: string | null;
  title?: string | null;
  total?: number | null;
  currency?: string | null;
  category?: string | null;
  occurred_on?: string | null;
  wallet?: string | null;
  payment_method?: string | null;
  receiptType?: string | null;
  items?: readonly ParsedReceiptItem[] | null;
  shopping_items?: ReadonlyArray<{ name?: string | null; item_name?: string | null; quantity?: number | null }> | null;
  follow_up_appointment?: ReceiptFollowUpAppointment | null;
}

export interface ReceiptBundleOptions {
  enabled?: boolean;
  getEnv?: (k: string) => string | undefined;
  currency?: string | null;
  maxInventoryItems?: number;
  maxShoppingItems?: number;
  lang?: "ar" | "en" | "tr";
}

/** Sanitizes free-text OCR/receipt fields: strips base64 blobs, control chars, prompt delimiters, and PII. */
function cleanReceiptText(raw: unknown, maxLen: number): string {
  if (typeof raw !== "string") return "";
  const stripped = raw.replace(BASE64_DATA_URI_RE, " ").trim();
  if (!stripped || RAW_BASE64_BLOB_RE.test(stripped)) return "";
  const redacted = redactNotificationText(stripped);
  return redacted
    .replace(/[\u0000-\u001f\u007f\u00ab\u00bb=]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLen);
}

function validIsoDate(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const s = raw.trim();
  if (!ISO_DATE_RE.test(s)) return null;
  const d = new Date(`${s}T00:00:00Z`);
  return Number.isFinite(d.getTime()) && d.toISOString().slice(0, 10) === s ? s : null;
}

function normalizeReceiptWallet(wallet: unknown, paymentMethod: unknown): "cash" | "card" | null {
  const raw = String(wallet ?? paymentMethod ?? "").trim().toLowerCase();
  if (raw === "cash") return "cash";
  if (raw === "card" || raw === "bank" || raw === "wallet") return "card";
  return null;
}

function formatMoneySummary(amount: number, currency: string): string {
  return currency ? `${amount} ${currency}` : `${amount}`;
}

/**
 * Turns a parsed receipt (merchant/total + purchased pantry items, follow-up shopping items, or follow-up appointment)
 * into strictly validated BundleLine entries whose tools all belong to BUNDLEABLE_TOOLS.
 * Returns [] if the receipt lacks a valid positive total or non-empty title/merchant.
 */
export function buildReceiptBundleLines(
  rawReceipt: unknown,
  options: Pick<ReceiptBundleOptions, "currency" | "maxInventoryItems" | "maxShoppingItems" | "lang"> = {},
): BundleLine[] {
  const lang = options.lang ?? "ar";
  if (!rawReceipt || typeof rawReceipt !== "object" || Array.isArray(rawReceipt)) return [];
  const r = rawReceipt as Record<string, unknown>;

  const rawTotal = Number(r.total);
  if (!Number.isFinite(rawTotal) || rawTotal <= 0 || rawTotal > MAX_RECEIPT_TOTAL) return [];
  const amount = Math.round(rawTotal * 100) / 100;
  if (amount <= 0) return [];

  const merchant = cleanReceiptText(r.store ?? r.storeName ?? r.merchant ?? r.merchant_name, 60);
  const title = cleanReceiptText(r.title, 80) || merchant;
  if (!title) return [];

  const currency = cleanReceiptText(r.currency ?? options.currency, 10);
  const category = cleanReceiptText(r.category, 40);
  const occurredOn = validIsoDate(r.occurred_on);
  const wallet = normalizeReceiptWallet(r.wallet, r.payment_method);

  const lines: BundleLine[] = [];
  const txnInput: Record<string, unknown> = {
    txn_kind: "expense",
    amount,
    title,
    source_type: "receipt",
    ...(merchant ? { merchant_name: merchant } : {}),
    ...(category ? { category } : {}),
    ...(occurredOn ? { occurred_on: occurredOn } : {}),
    ...(wallet ? { wallet } : {}),
  };
  lines.push({
    tool: "log_transaction",
    input: txnInput,
    summary: (lang === "en" ? `Expense: ${formatMoneySummary(amount, currency)} — ${title}`
      : lang === "tr" ? `Harcama: ${formatMoneySummary(amount, currency)} — ${title}`
      : `مصروف: ${formatMoneySummary(amount, currency)} — ${title}`) +
      (occurredOn ? (lang === "en" ? ` — on ${occurredOn}` : lang === "tr" ? ` — ${occurredOn}` : ` — بتاريخ ${occurredOn}`) : "") +
      (category ? ` (${category})` : ""),
  });

  const maxInv = Math.max(0, Math.min(MAX_RECEIPT_INVENTORY_ITEMS, Math.floor(options.maxInventoryItems ?? MAX_RECEIPT_INVENTORY_ITEMS)));
  const maxShop = Math.max(0, Math.min(MAX_RECEIPT_SHOPPING_ITEMS, Math.floor(options.maxShoppingItems ?? MAX_RECEIPT_SHOPPING_ITEMS)));

  const receiptType = String(r.receiptType ?? "").trim().toLowerCase();
  const allowPantry = !NON_PANTRY_RECEIPT_TYPES.has(receiptType);

  const seenInv = new Set<string>();
  const seenShop = new Set<string>();
  let invCount = 0;
  let shopCount = 0;

  const rawItems = Array.isArray(r.items) ? r.items : [];
  for (const rawIt of rawItems) {
    if (lines.length >= MAX_RECEIPT_BUNDLE_LINES) break;
    if (!rawIt || typeof rawIt !== "object") continue;
    const it = rawIt as Record<string, unknown>;
    const name = cleanReceiptText(it.name ?? it.item_name, 40);
    if (name.length < 2) continue;

    const rawQty = it.quantity == null ? 1 : Number(it.quantity);
    if (!Number.isFinite(rawQty) || rawQty <= 0) continue;

    if (it.price !== undefined && it.price !== null) {
      const p = Number(it.price);
      if (!Number.isFinite(p) || p < 0 || p > MAX_RECEIPT_TOTAL) continue;
    }

    const target = it.target === "shopping" ? "shopping" : "inventory";
    const key = name.toLowerCase();

    if (target === "shopping") {
      if (shopCount >= maxShop || seenShop.has(key)) continue;
      seenShop.add(key);
      const quantity = Math.min(100, Math.max(1, Math.round(rawQty)));
      lines.push({
        tool: "add_shopping_item",
        input: { item_name: name, quantity },
        summary: lang === "en" ? `Shopping list: ${name} × ${quantity}`
          : lang === "tr" ? `Alışveriş listesi: ${name} × ${quantity}`
          : `قايمة الشرا: ${name} × ${quantity}`,
      });
      shopCount++;
      continue;
    }

    if (!allowPantry || invCount >= maxInv || seenInv.has(key)) continue;
    seenInv.add(key);
    const quantity = Math.min(999, Math.max(1, Math.round(rawQty)));
    const rawCat = cleanReceiptText(it.category, 30);
    const invCategory = RECEIPT_INVENTORY_CATEGORIES.has(rawCat) ? rawCat : "البقالة";
    const unit = cleanReceiptText(it.unit, 20);
    lines.push({
      tool: "add_inventory_item",
      input: {
        item_name: name,
        quantity,
        category: invCategory,
        ...(unit ? { unit } : {}),
      },
      summary: lang === "en" ? `Pantry: ${name} × ${quantity}`
        : lang === "tr" ? `Kiler: ${name} × ${quantity}`
        : `مخزون: ${name} × ${quantity}`,
    });
    invCount++;
  }

  const rawShopItems = Array.isArray(r.shopping_items) ? r.shopping_items : [];
  for (const rawShop of rawShopItems) {
    if (lines.length >= MAX_RECEIPT_BUNDLE_LINES || shopCount >= maxShop) break;
    if (!rawShop || typeof rawShop !== "object") continue;
    const s = rawShop as Record<string, unknown>;
    const name = cleanReceiptText(s.name ?? s.item_name, 40);
    if (name.length < 2) continue;
    const rawQty = s.quantity == null ? 1 : Number(s.quantity);
    if (!Number.isFinite(rawQty) || rawQty <= 0) continue;
    const key = name.toLowerCase();
    if (seenShop.has(key)) continue;
    seenShop.add(key);
    const quantity = Math.min(100, Math.max(1, Math.round(rawQty)));
    lines.push({
      tool: "add_shopping_item",
      input: { item_name: name, quantity },
      summary: lang === "en" ? `Shopping list: ${name} × ${quantity}`
        : lang === "tr" ? `Alışveriş listesi: ${name} × ${quantity}`
        : `قايمة الشرا: ${name} × ${quantity}`,
    });
    shopCount++;
  }

  if (lines.length < MAX_RECEIPT_BUNDLE_LINES && r.follow_up_appointment && typeof r.follow_up_appointment === "object") {
    const a = r.follow_up_appointment as Record<string, unknown>;
    const apptTitle = cleanReceiptText(a.title, 160);
    const startsAt = typeof a.starts_at === "string" ? a.starts_at.trim() : "";
    if (apptTitle.length >= 2 && ISO_WITH_ZONE_RE.test(startsAt) && Number.isFinite(Date.parse(startsAt))) {
      const forPerson = cleanReceiptText(a.for_person, 40);
      const rawKind = typeof a.kind === "string" ? a.kind.trim().toLowerCase() : "";
      const kind = VALID_APPOINTMENT_KINDS.has(rawKind) ? rawKind : "";
      lines.push({
        tool: "add_appointment",
        input: {
          title: apptTitle,
          starts_at: startsAt,
          ...(forPerson ? { for_person: forPerson } : {}),
          ...(kind ? { kind } : {}),
        },
        summary: lang === "en" ? `Appointment: ${apptTitle}${forPerson ? ` (${forPerson})` : ""} — ${startsAt}`
          : lang === "tr" ? `Randevu: ${apptTitle}${forPerson ? ` (${forPerson})` : ""} — ${startsAt}`
          : `ميعاد: ${apptTitle}${forPerson ? ` (${forPerson})` : ""} — ${startsAt}`,
      });
    }
  }

  return lines.filter((l) => BUNDLEABLE_TOOLS.has(l.tool)).slice(0, MAX_RECEIPT_BUNDLE_LINES);
}

/**
 * Turns a parsed receipt into a single confirmable BundleCard when ZAD_ONE_CARD is enabled
 * AND the receipt yields 2+ valid bundleable writes. Returns null otherwise.
 */
export function bundleReceiptWrites(
  rawReceipt: unknown,
  options: ReceiptBundleOptions = {},
): BundleCard | null {
  const enabled = options.enabled ?? (options.getEnv ? oneCardEnabled(options.getEnv) : false);
  if (!enabled) return null;
  const lines = buildReceiptBundleLines(rawReceipt, options);
  if (!shouldBundle(true, lines.map((l) => l.tool))) return null;
  return bundleProposal(lines);
}

/** Confirmation prompt for a receipt bundle card. */
export function receiptBundleReply(card: BundleCard, lang: "ar" | "en" | "tr" = "ar"): string {
  const n = card.input.items.length;
  if (lang === "en") return `I prepared ${n} items from the receipt in one card: ${card.input.items.map((l) => l.summary).join(", ")}. Review and confirm.`;
  if (lang === "tr") return `Fişten ${n} işlemi tek kartta hazırladım: ${card.input.items.map((l) => l.summary).join(", ")}. Kontrol edip onaylayın.`;
  return `جهّزتلك ${n} عمليات من الفاتورة في كارت واحد: ${card.summary}. راجعهم وقول تمام.`;
}

export interface BundleOutcome { ok: boolean; summary: string; results: Array<{ tool: string; ok: boolean; summary: string }> }

/**
 * Runs the lines the customer kept, in order. A refused or thrown line is reported by name and the
 * rest still run (and stay committed): nothing is dropped silently.
 */
export async function confirmBundle(
  rawItems: unknown,
  run: (tool: string, input: Record<string, unknown>) => Promise<string>,
): Promise<BundleOutcome> {
  const items = Array.isArray(rawItems) ? rawItems : [];
  const results: BundleOutcome["results"] = [];
  for (const it of items) {
    const tool = String((it as any)?.tool ?? "");
    const input = ((it as any)?.input ?? {}) as Record<string, unknown>;
    if (!BUNDLEABLE_TOOLS.has(tool)) { results.push({ tool, ok: false, summary: "مرفوض: أداة مش مسموحة في الكارت" }); continue; }
    try {
      const summary = await run(tool, input);
      results.push({ tool, ok: !summary.startsWith("مرفوض:"), summary });
    } catch (e) {
      results.push({ tool, ok: false, summary: `مرفوض: ${e instanceof Error ? e.message : "فشل"}` });
    }
  }
  const failed = results.filter((r) => !r.ok);
  const summary = failed.length === 0
    ? `اتسجّل ${results.length}`
    : `اتسجّل ${results.length - failed.length} من ${results.length}. ما اتسجّلش: ${failed.map((f) => f.summary).join("، ")}`;
  return { ok: results.length > 0 && failed.length === 0, summary, results };
}
