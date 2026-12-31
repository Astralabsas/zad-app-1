// سعر صنف من بنود فواتير العميل نفسه (zad_purchases.lines) — قبل أي بحث نت.
//
// بلاغ المالك ٢٠٢٦-١١-٢٨: سجّل فاتورة «بشاير للخضراوات» بأصنافها وأسعارها (منها الملوخية)، وسأل البوت
// «سعر الملوخية كام» فرد «تفاصيل الأصناف مش ظاهرة». السبب: ماكانش فيه أداة بتقرا بنود الفواتير؛ كلها كانت
// بتقرا بحث النت أو لقطة الإجمالي. بند الفاتورة `price` = إجمالي البند، فسعر الوحدة = price ÷ quantity.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { normalizeItemName, samePantryItem, unitKey } from "./pantryMatch.ts";
import { offerMatchesNeed } from "./productIdentity.ts";
import { sameStore, storeKey } from "./shared.ts";
import { householdFamilyId } from "../_shared/household.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { householdUserIds } from "./restockJudge.ts";

const PACKAGE_NAME = /^[a-z0-9_]+(\.[a-z0-9_]+)+$/i;
const ITEM_LIST_SEP = /[,،+؛;\n]/;
const QTY_UNIT_RE =
  /(?:^|\s)\d+(?:[.,]\d+)?\s*(?:كيلوجرام|كيلوغرام|كيلو|كجم|كغ|kg|جرام|غرام|جم|غ|g|ليتر|لتر|l|ملليلتر|مللي|ملل|مل|ml|علبة|علبه|كيس|زجاجة|زجاجه|ازازة|ازازه|قطعة|قطعه|حبة|حبه|باكو|كرتونة|كرتونه|عبوة|عبوه|شيكارة|شيكاره|برطمان|pack|pcs?|ea|box|bottle|bag)(?=\s|$)|(?:\d+\s*[×xX]\s*\S|\S\s*[×xX]\s*\d+)/iu;
const PACK_SIZE_RE =
  /(?:^|[^\d.])(\d+(?:\.\d+)?)\s*(كيلوجرام|كيلوغرام|كيلو|كجم|كغ|kilograms?|kilos?|kgs?|جرام|غرام|جم|غ|grams?|gms?|gr|g|ملليلتر|مللي|ملل|مل|milliliters?|mls?|ml|ليتر|لتر|liters?|litres?|ltr|lt|l)(?=$|[^\p{L}])/iu;

const GENERIC_SHOP_TITLES = new Set([
  "بقالة", "سوبر ماركت", "ماركت", "هايبر ماركت", "مشتريات", "مشتريات البيت", "مشتريات المنزل",
  "طعام", "أكل", "طعام ومشروبات", "خضار", "خضراوات", "خضروات", "فواكه", "فاكهة", "خضار وفواكه",
  "ألبان", "لحوم", "دواجن", "أسماك", "مخبوزات", "منظفات", "عناية", "عناية شخصية",
  "صيدلية", "أدوية", "دواء", "مطاعم", "مطعم", "فواتير", "مواصلات", "ملابس",
  "مصروف", "مصروفات", "مصاريف", "أخرى", "عام", "غير مصنف", "بدون وصف", "من غير وصف",
  "خصم سريع", "دفع", "شراء", "تسوق", "طلبات البيت", "احتياجات البيت",
  "groceries", "grocery", "shopping", "food", "supermarket", "hypermarket", "market",
  "pharmacy", "other", "general", "misc", "expense", "expenses", "purchase", "purchases",
  "bills", "transport", "clothes", "restaurants", "restaurant",
].map(normalizeItemName));

function cleanCurrency(c: unknown): string | null {
  const s = typeof c === "string" ? c.trim() : "";
  return s.length > 0 ? s : null;
}

function toAsciiDigits(s: string): string {
  return s
    .replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660))
    .replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x6f0))
    .replace(/٫/g, ".");
}

function titleMatchesBoughtLines(title: string, lines: unknown): boolean {
  if (!Array.isArray(lines) || lines.length === 0) return false;
  const nt = normalizeItemName(title);
  if (!nt) return false;
  const tWords = nt.split(" ").filter(Boolean);
  const tExpanded = new Set<string>();
  for (const w of tWords) {
    tExpanded.add(w);
    if (w.startsWith("و") && w.length >= 4) {
      const rest = w.slice(1);
      tExpanded.add(rest);
      if (rest.startsWith("ال") && rest.length > 2) tExpanded.add(rest.slice(2));
    }
  }
  for (const raw of lines as Array<Record<string, unknown>>) {
    const names = [raw?.name, raw?.product].filter((n): n is string => typeof n === "string" && n.trim().length > 0);
    for (const ln of names) {
      if (samePantryItem(title, ln)) return true;
      const nln = normalizeItemName(ln);
      if (nln.length < 2) continue;
      const lnWords = nln.split(" ").filter(Boolean);
      if (lnWords.every((w) => tExpanded.has(w))) return true;
      const lnSet = new Set(lnWords);
      if (tWords.every((w) => lnSet.has(w))) return true;
    }
  }
  return false;
}

function shopFromTx(
  tx: { merchant_name?: string | null; title?: string | null } | undefined,
  lines: unknown,
): string | null {
  if (!tx) return null;
  const merchant = String(tx.merchant_name ?? "").trim().replace(/\s+/g, " ");
  if (merchant.length >= 2 && !PACKAGE_NAME.test(merchant)) return merchant;
  const title = String(tx.title ?? "").trim().replace(/\s+/g, " ");
  if (title.length < 2 || title.length > 40) return null;
  if (PACKAGE_NAME.test(title)) return null;
  if (title.split(" ").length > 4) return null;
  if (ITEM_LIST_SEP.test(title)) return null;
  if (QTY_UNIT_RE.test(toAsciiDigits(title))) return null;
  if (GENERIC_SHOP_TITLES.has(normalizeItemName(title))) return null;
  if (titleMatchesBoughtLines(title, lines)) return null;
  return title;
}

export function canonicalUnit(unit: string | null | undefined): string {
  const k = unitKey(unit).replace(/ة/g, "ه");
  if (["جم", "جرام", "غرام", "غ", "g", "gm", "gms", "gr", "gram", "grams"].includes(k)) return "g";
  if (["مل", "ملل", "مللي", "ملليلتر", "ml", "mls"].includes(k)) return "ml";
  return k;
}

function realQty(raw: unknown): number | null {
  if (raw === null || raw === undefined || typeof raw === "boolean") return null;
  if (typeof raw === "string" && raw.trim() === "") return null;
  const n = Number(raw);
  return Number.isFinite(n) && n > 0 ? n : null;
}

function extractPackSize(name: string): string | null {
  const m = PACK_SIZE_RE.exec(toAsciiDigits(name));
  if (!m) return null;
  const num = Number(m[1]);
  if (!Number.isFinite(num) || !(num > 0)) return null;
  const rawUnit = m[2].toLowerCase();
  const isKg = /^(?:كيلو|كجم|كغ|kg|kilo)/i.test(rawUnit);
  const isG = /^(?:جرام|غرام|جم|غ|g)/i.test(rawUnit);
  const isMl = /^(?:مل|ml|milliliter)/i.test(rawUnit);
  const base = isKg || isG ? "g" : "ml";
  const factor = isKg || (!isG && !isMl) ? 1000 : 1;
  return `${Math.round(num * factor * 100) / 100}${base}`;
}

function isSameShop(a: string, b: string): boolean {
  if (sameStore(a, b)) return true;
  const ka = storeKey(a);
  const kb = storeKey(b);
  if (ka && kb && ka === kb) return true;
  return a.trim().toLowerCase() === b.trim().toLowerCase();
}

function matchesLineItem(lineName: string, item: string): boolean {
  return samePantryItem(lineName, item) || offerMatchesNeed(lineName, item) || offerMatchesNeed(item, lineName);
}

export interface PurchaseRow {
  id?: string;
  created_at?: string | null;
  lines?: unknown;
  shop?: string | null;
}

export interface OwnPrice {
  name: string;
  unitPrice: number;
  total: number;
  quantity: number;
  unit: string | null;
  at: string | null;
  shop: string | null;
}

/** أحدث الأسعار المسجّلة للصنف (الأحدث الأول). بند من غير سعر أو من غير كمية مابيتحسبش. */
export function ownPricesFor(rows: PurchaseRow[], item: string): OwnPrice[] {
  const key = normalizeItemName(item);
  if (key.length < 2) return [];
  const out: OwnPrice[] = [];
  for (const r of rows) {
    if (!Array.isArray(r.lines)) continue;
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const names = [raw?.name, raw?.product].filter((n): n is string => typeof n === "string" && n.trim().length > 0);
      if (!names.some((n) => samePantryItem(n, item) || normalizeItemName(n).includes(key))) continue;
      const total = Number(raw.price);
      const qty = Number(raw.quantity) > 0 ? Number(raw.quantity) : 1;
      if (!(total > 0)) continue;
      out.push({
        name: String(names[0]), unitPrice: Math.round((total / qty) * 100) / 100, total, quantity: qty,
        unit: typeof raw.unit === "string" && raw.unit.trim() ? raw.unit.trim() : null,
        at: r.created_at ?? null, shop: r.shop ?? null,
      });
    }
  }
  return out.sort((a, b) => String(b.at ?? "").localeCompare(String(a.at ?? "")));
}

/** رد للموديل: الأسعار الفعلية المسجّلة بتاريخها، أو null لو مفيش (يكمّل بحث النت). */
export function ownPriceReply(prices: OwnPrice[], item: string, currency: string | null): string | null {
  if (prices.length === 0) return null;
  const cur = currency ? ` ${currency}` : "";
  const lines = prices.slice(0, 3).map((p) => {
    const day = p.at ? String(p.at).slice(0, 10) : "تاريخ مش مسجّل";
    const per = p.unit ? ` لكل ${p.unit}` : " للوحدة";
    return `- ${p.name}: ${p.unitPrice}${cur}${per} (البند ${p.total}${cur} × ${p.quantity})${p.shop ? ` من ${p.shop}` : ""} — ${day}`;
  });
  return `سعر "${item}" من فواتير العميل نفسه (مسجّل، مش تقدير):\n${lines.join("\n")}`;
}

/** سعر الصنف من فواتير العميل (آخر ١٨٠ يوم) أو null = مفيش بنود بالصنف، والمنادي يكمّل بحث النت. */
export async function ownPriceAnswer(
  sb: SupabaseClient, userId: string, item: string, currency: string | null,
): Promise<string | null> {
  const wanted = item.trim();
  if (wanted.length < 2) return null;
  const since = new Date(Date.now() - 180 * 86_400_000).toISOString();
  const { data: purchases } = await sb.from("zad_purchases").select("id,lines,created_at,transaction_id")
    .eq("user_id", userId).gte("created_at", since).order("created_at", { ascending: false }).limit(300);
  const rows = (purchases ?? []) as Array<{ lines: unknown; created_at: string; transaction_id: string }>;
  const matching = rows.filter((r) => ownPricesFor([r], wanted).length > 0);
  if (matching.length === 0) return null;
  const { data: tx } = await sb.from("zad_transactions").select("id,merchant_name,title")
    .in("id", matching.map((r) => r.transaction_id).slice(0, 20));
  const txById = new Map(
    ((tx ?? []) as Array<{ id: string; merchant_name?: string | null; title?: string | null }>).map((x) => [x.id, x]),
  );
  return ownPriceReply(
    ownPricesFor(rows.map((r) => ({ ...r, shop: shopFromTx(txById.get(r.transaction_id), r.lines) })), wanted),
    wanted,
    currency,
  );
}

// ── العرض قصاد اللي دفعه (بند ٤٩) ──────────────────────────────────────────────
// فواتير الحساب نفسه بس (zad_purchases مقروءة لصاحبها بس). السعر بيتعرض باسم البند اللي اتشرى، و«أرخص بكذا» بتتقال بس
// لو هو نفس الاسم ونفس العبوة (رقم المقاس في الاسم، والوحدة قطعة) ونفس العملة — غير كده مفيش خصم مؤلَّف.

// خضار وفاكهة ولحوم وسمك: بند «١» من غير وزن معناه المبلغ المدفوع، مش سعر الكيلو.
const BY_WEIGHT = new RegExp(
  "^(?:ال)?(?:طماطم|خيار|بطاطس|بطاطا|بصل|جزر|فلفل|كوسه|كوسا|باذنجان|موز|برتقال|يوسفي|تفاح|عنب|فراوله|مانجو|بطيخ|" +
    "كمثري|خوخ|جوافه|خضار|فاكهه|فواكه|فراخ|دجاج|صدور|وراك|لحم|لحمه|سمك|جمبري|كبده|كفته|بانيه|سجق)(?= |$)",
);
const lineName = (raw: Record<string, unknown>) =>
  [raw?.name, raw?.product].find((n): n is string => typeof n === "string" && n.trim().length > 0);
const counted = (unit: unknown) => ["", "piece"].includes(unitKey(typeof unit === "string" ? unit : null));
const unweighed = (raw: Record<string, unknown>) =>
  counted(raw?.unit) && !(Number(raw?.quantity) > 1) && BY_WEIGHT.test(normalizeItemName(lineName(raw) ?? ""));

export function dropUnweighed(rows: readonly PaidRow[]): PaidRow[] {
  return rows.map((r) =>
    Array.isArray(r.lines) ? { ...r, lines: (r.lines as Array<Record<string, unknown>>).filter((l) => !unweighed(l)) } : r
  );
}

/** The latest amount this home paid for [item] on a line with no weight. */
export function unweighedPaid(rows: readonly PaidRow[], item: string, currency: string): { price: number; at: string | null } | null {
  const cur = String(currency ?? "").trim().toUpperCase();
  if (!cur) return null;
  const found: Array<{ price: number; at: string | null }> = [];
  for (const r of rows) {
    if (r.by_house === true || !Array.isArray(r.lines)) continue;
    if (String(r.currency ?? "").trim().toUpperCase() !== cur) continue;
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const name = lineName(raw), price = Number(raw?.price);
      if (name && Number.isFinite(price) && price > 0 && unweighed(raw) && matchesLineItem(name, item)) found.push({ price, at: r.created_at ?? null });
    }
  }
  return found.sort((a, b) => String(b.at ?? "").localeCompare(String(a.at ?? "")))[0] ?? null;
}

/** Lines of one item with both weighed and piece receipts: only the weighed ones count, per kilo. */
function weighedFirst(rows: readonly PaidRow[], item: string): PaidRow[] {
  const own = dropUnweighed(rows.filter((r) => r.by_house !== true));
  const mine = (l: Record<string, unknown>) => {
    const name = lineName(l);
    return !!name && matchesLineItem(name, item);
  };
  const weightUnit = (l: Record<string, unknown>) => canonicalUnit(typeof l?.unit === "string" ? l.unit : null);
  const weighed = (l: Record<string, unknown>) => ["g", "kg"].includes(weightUnit(l));
  const validWeighed = (l: Record<string, unknown>) => weighed(l) && realQty(l?.quantity) !== null;
  const lines = own.flatMap((r) => Array.isArray(r.lines) ? (r.lines as Array<Record<string, unknown>>).filter(mine) : []);
  const dropCounted = lines.some(validWeighed) && lines.some((l) => counted(l?.unit));
  return own.map((r) => {
    if (!Array.isArray(r.lines)) return r;
    const out: Array<Record<string, unknown>> = [];
    for (const l of r.lines as Array<Record<string, unknown>>) {
      if (!mine(l)) continue;
      if (weighed(l)) {
        const qty = realQty(l.quantity);
        if (qty === null) continue;
        out.push(weightUnit(l) === "g" ? { ...l, unit: "كيلو", quantity: qty / 1000 } : l);
        continue;
      }
      if (dropCounted && counted(l?.unit)) continue;
      out.push(l);
    }
    return { ...r, lines: out };
  });
}

export interface PaidRow extends PurchaseRow {
  currency?: string | null;
  /** فاتورة فرد تاني في البيت شارك مصروفه معاه — بيتقال «البيت دفع»، من غير مين. */
  by_house?: boolean;
}

export interface PaidBefore {
  name: string;
  price: number;
  at: string | null;
  /** الوحدة اللي السعر محسوب عليها لما تكون بالوزن («كيلو»). */
  unit?: string;
  /** الفرق لصالح العرض، أو null لو المقارنة مش أكيدة. */
  cheaper_by: number | null;
  by_house?: boolean;
}

/** آخر سعر دفعه في [item] بنفس عملة العرض، أو null. نقي. */
export function paidBefore(rows: readonly PaidRow[], item: string, price: number, currency: string | null | undefined): PaidBefore | null {
  const cur = String(currency ?? "").trim().toUpperCase();
  if (!cur || !item.trim()) return null;
  const mine = rows.filter((r) => String(r.currency ?? "").trim().toUpperCase() === cur);
  const found: Array<OwnPrice & { same: boolean; by_house: boolean; perUnit?: string }> = [];
  for (const r of mine) {
    if (!Array.isArray(r.lines)) continue;
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const name = [raw?.name, raw?.product].find((n): n is string => typeof n === "string" && n.trim().length > 0);
      const total = Number(raw?.price);
      if (!name || !Number.isFinite(total) || !(total > 0)) continue;
      const same = samePantryItem(name, item);
      if (!same && !offerMatchesNeed(name, item)) continue;
      const cu = canonicalUnit(typeof raw.unit === "string" ? raw.unit : null);
      let qty: number;
      let perUnit: string | undefined;
      if (cu === "g" || cu === "kg") {
        const rq = realQty(raw.quantity);
        if (rq === null) continue;
        qty = cu === "g" ? rq / 1000 : rq;
        perUnit = "كيلو";
      } else {
        qty = Number(raw.quantity) > 0 ? Number(raw.quantity) : 1;
      }
      found.push({
        name, same, total, quantity: qty, by_house: r.by_house === true, unitPrice: Math.round((total / qty) * 100) / 100,
        unit: typeof raw.unit === "string" ? raw.unit : null, perUnit, at: r.created_at ?? null, shop: null,
      });
    }
  }
  // نفس الصنف بالظبط الأول، وبعده الأحدث.
  found.sort((a, b) => Number(b.same) - Number(a.same) || String(b.at ?? "").localeCompare(String(a.at ?? "")));
  const best = found[0];
  if (!best) return null;
  const comparable = best.same && /\d/.test(normalizeItemName(best.name)) && unitKey(best.unit) === "piece";
  const diff = Math.round((best.unitPrice - price) * 100) / 100;
  return {
    name: best.name, price: best.unitPrice, at: best.at,
    ...(best.perUnit ? { unit: best.perUnit } : {}),
    cheaper_by: comparable && price > 0 && diff > 0 ? diff : null,
    ...(best.by_house ? { by_house: true } : {}),
  };
}

/**
 * مين فواتيره تتحسب: هو، ومعاه أفراد بيته اللي شاركوا «مصروفهم» معاه بموافقتهم (zad_family_shares scope=spending).
 * غير كده فاتورة الفرد خاصة بيه. أي فشل = هو بس.
 */
export async function spendingVisibleUsers(sb: SupabaseClient, userId: string): Promise<string[]> {
  try {
    const others = (await householdUserIds(sb, userId, await householdFamilyId(sb, userId))).filter((u) => u !== userId);
    const scope = await loadFamilyScope(sb, userId);
    return [userId, ...others.filter((owner) => scope.grants(owner, "spending"))];
  } catch {
    return [userId];
  }
}

/** بنود الفواتير المسموح بيها (آخر ١٨٠ يوم) وعملة كل فاتورة. أي فشل = من غيرها. */
export async function loadPaidRows(
  sb: SupabaseClient, userId: string, now = Date.now(), scope: "shared" | "own" = "shared",
): Promise<PaidRow[]> {
  try {
    // own = فواتير العميل نفسه بس، في كل بيوته (من غير فلتر بيت). shared = ومعاها مصروف اللي شاركوه.
    const users = scope === "own" ? [userId] : await spendingVisibleUsers(sb, userId);
    const { data } = await sb.from("zad_purchases").select("user_id,lines,created_at,transaction_id")
      .in("user_id", users).gte("created_at", new Date(now - 180 * 86_400_000).toISOString())
      .order("created_at", { ascending: false }).limit(300);
    const rows = (data ?? []) as Array<{ user_id: string; lines: unknown; created_at: string; transaction_id: string }>;
    if (!rows.length) return [];
    const ownTxIds = [...new Set(rows.filter((r) => r.user_id === userId && r.transaction_id).map((r) => r.transaction_id))];
    const otherUsers = [...new Set(rows.filter((r) => r.user_id !== userId).map((r) => r.user_id))];
    const otherTxIds = [...new Set(rows.filter((r) => r.user_id !== userId && r.transaction_id).map((r) => r.transaction_id))];

    type OwnTx = { id: string; currency: string | null; merchant_name?: string | null; title?: string | null };
    type OtherTx = { id: string; currency: string | null };
    const [ownTxRes, otherTxRes] = await Promise.all([
      ownTxIds.length > 0
        ? sb.from("zad_transactions").select("id,currency,merchant_name,title").in("user_id", [userId]).in("id", ownTxIds)
        : Promise.resolve({ data: [], error: null }),
      otherTxIds.length > 0 && otherUsers.length > 0
        ? sb.from("zad_transactions").select("id,currency").in("user_id", otherUsers).in("id", otherTxIds)
        : Promise.resolve({ data: [], error: null }),
    ]);

    const txInfo = new Map<string, { currency: string | null; merchant_name?: string | null; title?: string | null }>();
    if (!ownTxRes.error) {
      for (const t of (ownTxRes.data ?? []) as OwnTx[]) {
        txInfo.set(t.id, { currency: cleanCurrency(t.currency), merchant_name: t.merchant_name, title: t.title });
      }
    }
    if (!otherTxRes.error) {
      for (const t of (otherTxRes.data ?? []) as OtherTx[]) {
        txInfo.set(t.id, { currency: cleanCurrency(t.currency) });
      }
    }

    const ownerIdsMissingCur = [...new Set(
      rows
        .filter((r) => {
          const info = txInfo.get(r.transaction_id);
          return info !== undefined && info.currency === null;
        })
        .map((r) => r.user_id),
    )];
    const homeCur = new Map<string, string | null>();
    if (ownerIdsMissingCur.length > 0) {
      try {
        const uRes = await sb.from("zad_users").select("id,currency").in("id", ownerIdsMissingCur);
        if (!uRes.error) {
          for (const u of (uRes.data ?? []) as Array<{ id: string; currency: string | null }>) {
            homeCur.set(u.id, cleanCurrency(u.currency));
          }
        }
      } catch {
        // تعذّر قراية عملة البيت: بتفضل null (مجهولة) ومابتدخلش المقارنات.
      }
    }

    return rows.map((r) => {
      const byHouse = r.user_id !== userId;
      const info = txInfo.get(r.transaction_id);
      const currency = info ? (info.currency ?? homeCur.get(r.user_id) ?? null) : null;
      return {
        lines: r.lines,
        created_at: r.created_at,
        currency,
        by_house: byHouse,
        shop: byHouse ? null : shopFromTx(info, r.lines),
      };
    });
  } catch {
    return [];
  }
}

export interface OwnShopPrice {
  shop: string;
  name: string;
  unitPrice: number;
  unit: string | null;
  packSize: string | null;
  at: string | null;
  comparable: boolean;
}

/**
 * أسعار الصنف من فواتير العميل نفسه لكل محل (الأحدث لكل محل).
 * المقارنة (وترتيب الأرخص أولاً) بس لو نفس الوحدة ونفس حجم العبوة؛ غير كده comparable=false والأحدث أولاً.
 */
export function ownShopPrices(
  rows: readonly PaidRow[],
  item: string,
  currency: string | null | undefined,
): OwnShopPrice[] {
  const cur = String(currency ?? "").trim().toUpperCase();
  if (!cur || !item.trim()) return [];
  const candidates: Array<Omit<OwnShopPrice, "comparable">> = [];
  for (const r of weighedFirst(rows, item)) {
    if (r.by_house === true) continue;
    const shop = typeof r.shop === "string" ? r.shop.trim() : "";
    if (!shop) continue;
    if (String(r.currency ?? "").trim().toUpperCase() !== cur) continue;
    if (!Array.isArray(r.lines)) continue;
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const name = [raw?.name, raw?.product].find((n): n is string => typeof n === "string" && n.trim().length > 0);
      if (!name || !matchesLineItem(name, item)) continue;
      const total = Number(raw?.price);
      if (!Number.isFinite(total) || !(total > 0)) continue;
      const rawQty = Number(raw?.quantity);
      const qty = Number.isFinite(rawQty) && rawQty > 0 ? rawQty : 1;
      const unit = typeof raw?.unit === "string" && raw.unit.trim() ? raw.unit.trim() : null;
      candidates.push({
        shop,
        name: name.trim(),
        unitPrice: Math.round((total / qty) * 100) / 100,
        unit,
        packSize: extractPackSize(name),
        at: r.created_at ?? null,
      });
    }
  }
  if (!candidates.length) return [];
  // الأحدث أولاً عشان ناخد آخر سعر لكل محل.
  candidates.sort((a, b) => String(b.at ?? "").localeCompare(String(a.at ?? "")));
  const latestPerShop: Array<Omit<OwnShopPrice, "comparable">> = [];
  for (const c of candidates) {
    if (!latestPerShop.some((k) => isSameShop(k.shop, c.shop))) latestPerShop.push(c);
  }
  const firstUnit = canonicalUnit(latestPerShop[0].unit);
  const firstPack = latestPerShop[0].packSize;
  const comparable = latestPerShop.length <= 1 ||
    latestPerShop.every((x) => canonicalUnit(x.unit) === firstUnit && x.packSize === firstPack);
  const out: OwnShopPrice[] = latestPerShop.map((x) => ({ ...x, comparable }));
  if (comparable) {
    out.sort((a, b) => a.unitPrice - b.unitPrice || String(b.at ?? "").localeCompare(String(a.at ?? "")));
  }
  return out;
}

export interface UsualBuy {
  quantity: number;
  unit: string | null;
  samples: number;
}

/**
 * الكمية المعتادة اللي العميل نفسه بيشتريها من [item]: الوسيط لأكثر وحدة متكررة (من غير خلط وحدات).
 * مابيخترعش كمية لو مش مسجّلة صراحةً في الفواتير.
 */
export function usualBuy(rows: readonly PaidRow[], item: string): UsualBuy | null {
  if (!item.trim()) return null;
  const groups = new Map<string, { quantities: number[]; displayUnit: string | null; newestAt: string; unitAt: string }>();
  for (const r of weighedFirst(rows, item)) {
    if (r.by_house === true || !Array.isArray(r.lines)) continue;
    const at = String(r.created_at ?? "");
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const name = [raw?.name, raw?.product].find((n): n is string => typeof n === "string" && n.trim().length > 0);
      if (!name || !matchesLineItem(name, item)) continue;
      if (raw?.quantity === null || raw?.quantity === undefined || typeof raw?.quantity === "boolean") continue;
      if (typeof raw.quantity === "string" && raw.quantity.trim() === "") continue;
      const qty = Number(raw.quantity);
      if (!Number.isFinite(qty) || !(qty > 0)) continue;
      const displayUnit = typeof raw?.unit === "string" && raw.unit.trim() ? raw.unit.trim() : null;
      const key = canonicalUnit(displayUnit);
      let g = groups.get(key);
      if (!g) {
        g = { quantities: [], displayUnit: null, newestAt: "", unitAt: "" };
        groups.set(key, g);
      }
      g.quantities.push(qty);
      if (at >= g.newestAt) g.newestAt = at;
      if (displayUnit !== null && (g.displayUnit === null || at >= g.unitAt)) {
        g.displayUnit = displayUnit;
        g.unitAt = at;
      }
    }
  }
  if (!groups.size) return null;
  const best = [...groups.values()].sort(
    (a, b) => b.quantities.length - a.quantities.length || b.newestAt.localeCompare(a.newestAt),
  )[0];
  const sorted = [...best.quantities].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  const median = sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  return {
    quantity: Math.round(median * 100) / 100,
    unit: best.displayUnit,
    samples: sorted.length,
  };
}

/** أقصى عروض في نداء `deals_paid`. */
export const DEALS_PAID_MAX = 150;

export interface HouseSpent {
  /** إجمالي بنود الصنف في فواتير البيت المسموحة (العميل + اللي شاركوا مصروفهم). */
  total: number;
  currency: string;
}

/** إجمالي إنفاق البيت على [item] بنفس عملة العرض، أو null. نقي. بيتعرض منفصل عن اللي العميل دفعه. */
export function householdSpentOn(rows: readonly PaidRow[], item: string, currency: string | null | undefined): HouseSpent | null {
  const cur = String(currency ?? "").trim().toUpperCase();
  if (!cur || !item.trim()) return null;
  let total = 0;
  for (const r of rows) {
    if (String(r.currency ?? "").trim().toUpperCase() !== cur || !Array.isArray(r.lines)) continue;
    for (const raw of r.lines as Array<Record<string, unknown>>) {
      const name = [raw?.name, raw?.product].find((n): n is string => typeof n === "string" && n.trim().length > 0);
      const t = Number(raw?.price);
      if (name && t > 0 && (samePantryItem(name, item) || offerMatchesNeed(name, item))) total += t;
    }
  }
  total = Math.round(total * 100) / 100;
  return total > 0 ? { total, currency: cur } : null;
}

/** أدمن البيت (الأب/الأم) بس. أي فشل = لأ. */
export async function isHouseholdAdmin(sb: SupabaseClient, userId: string): Promise<boolean> {
  try {
    const r = await sb.from("family_members").select("role").eq("user_id", userId).eq("role", "admin").limit(1);
    return !r.error && (r.data?.length ?? 0) > 0;
  } catch {
    return false;
  }
}

/**
 * تبويب العروض: لكل عرض اتبعت (بترتيبه) اللي البيت دفعه فيه، أو null. وضع الأطفال = مفيش. القراية بالفواتير المسموحة بس.
 */
export async function paidForDeals(
  sb: SupabaseClient, userId: string, items: unknown,
): Promise<{ paid: Array<PaidBefore | null>; house: Array<HouseSpent | null> }> {
  if (!Array.isArray(items) || !items.length) return { paid: [], house: [] };
  const asked = items.slice(0, DEALS_PAID_MAX) as Array<{ item?: unknown; price?: unknown; currency?: unknown }>;
  const child = await sb.from("family_members").select("role").eq("user_id", userId).eq("role", "child").limit(1)
    .then((r) => r.error ? true : (r.data?.length ?? 0) > 0, () => true);
  if (child) return { paid: asked.map(() => null), house: asked.map(() => null) };
  // الإجابة الأساسية: اللي العميل دفعه هو بس. مصروف باقي الأفراد مابيدخلهاش أبداً.
  const rows = await loadPaidRows(sb, userId, Date.now(), "own");
  const paid = asked.map((d) => paidBefore(rows, String(d.item ?? "").slice(0, 80), Number(d.price), String(d.currency ?? "")));
  // سطر تاني منفصل للأدمن بس، وبحدود موافقة مشاركة المصروف.
  if (!(await isHouseholdAdmin(sb, userId))) return { paid, house: asked.map(() => null) };
  const shared = await loadPaidRows(sb, userId, Date.now(), "shared");
  return { paid, house: asked.map((d) => householdSpentOn(shared, String(d.item ?? "").slice(0, 80), String(d.currency ?? ""))) };
}
