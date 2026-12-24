// sheinPicks.ts — منتجات SHEIN لكل عميل على حسب احتياجه (بند ٣٤، المالك ٢٠٢٦-١٢-٠٦): من غير كتالوج ثابت.
//
// الإشارات (بقواعد، من غير موديل): قايمة الشراء المفتوحة، اللي هيخلص من المخزن، اللي بيحبه (ملاحظات zad_memory
// «deal_affinity» وكل «مش بيحب» بيمنع)، موسم بلده القريب، والرائج من كتالوج zad_shein_products كاحتياطي أخير.
// الاكتشاف: بحث الويب الموجود (web_search في zad-core-intelligence، متخزّن عندهم) على shein.com، وبنقبل صفحات المنتج بس.
// الصورة: og:image من صفحة المنتج نفسها (_shared/pagePreview.ts). العنوان من نتيجة البحث، والسعر بس لو اتقرا فيها.
// اللينك اللي بيكسب مش هنا: zad_shein_picks_for بيطلّع لينك لوحة SHEIN الشغال (onelink فيه koc_id) المناسب لبلد العميل
// وفئة المنتج. صفحة المنتج بتتحفظ للصورة والعنوان بس، ومابتتبعتش للعميل. مفيش باراميتر بيتركّب على أي لينك (commissionLinks.ts).
//
// الخصوصية: الصف بتاع صاحبه بس. حساب الطفل وتركيا مابيدوّروش أصلاً. أي فشل = من غير منتجات، مش خطأ.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { fetchPreviewImage } from "../_shared/pagePreview.ts";
import { type Env, sheinProductPage } from "../_shared/commissionLinks.ts";
import { isGroceryTerm } from "../_shared/groceryLexicon.ts";
import { type Affinity, dealRelevance, likedTerms, loadAffinity, normalizeTerm } from "../_shared/dealRelevance.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { upcomingCalendarSeasons } from "../_shared/seasonCalendar.ts";
import { SHEIN_TOPIC, withProductLinks } from "./chatDeals.ts";
import { runningOutNames } from "./tasteDeals.ts";

export type SheinSignal = "shopping" | "needed" | "liked" | "season" | "trending";

export interface SheinSignals {
  shopping: string[];
  needed: string[];
  liked: string[];
  season: string[];
  trending: string[];
  /** ملاحظات الذوق (بيحب/مش بيحب)؛ «مش بيحب» بيمنع الكلمة. */
  affinities: Affinity[];
}

export interface SheinQuery {
  term: string;
  signal: SheinSignal;
}

export const SHEIN_MAX_QUERIES = 3;
export const SHEIN_MAX_PICKS = 8;
export const SHEIN_PER_QUERY = 3;
export const SHEIN_PICK_DAYS = 7;
/** أقل مدة بين تحديثين لنفس العميل. */
export const SHEIN_REFRESH_HOURS = 20;

const ORDER: SheinSignal[] = ["shopping", "needed", "liked", "season", "trending"];

/**
 * الكلمات اللي هندوّر بيها، بالأولوية: قايمة الشراء، المخزن، الذوق، الموسم، الرائج. SHEIN بتبيع لبس وبيت وأطفال مش بقالة
 * (SHEIN_TOPIC نفس تعريف الشات)، وأي حاجة قال إنه مش بيحبها بتتشال. بحد أقصى لكل إشارة [perSignal].
 */
export function sheinQueries(s: SheinSignals, max = SHEIN_MAX_QUERIES, perSignal = 2): SheinQuery[] {
  const out: SheinQuery[] = [];
  const seen = new Set<string>();
  for (const signal of ORDER) {
    let taken = 0;
    for (const raw of s[signal]) {
      const term = String(raw ?? "").replace(/\s+/g, " ").trim().slice(0, 60);
      const key = normalizeTerm(term);
      if (key.length < 2 || seen.has(key) || isGroceryTerm(term) || !SHEIN_TOPIC.test(key)) continue;
      if (dealRelevance({ item: term }, s.affinities).blocked) continue;
      seen.add(key);
      out.push({ term, signal });
      if (++taken >= perSignal || out.length >= max) break;
    }
    if (out.length >= max) break;
  }
  return out;
}

const HOME_TERMS = ["مفارش سرير", "ستاير", "ديكور البيت", "تنظيم المطبخ", "مخدات", "سجادة صغيرة"];
const WOMEN_TERMS = ["فستان", "بلوزة", "شنطة حريمي", "اكسسوارات", "جيبة", "بنطلون حريمي"];
const MEN_TERMS = ["قميص رجالي", "بنطلون رجالي", "جزمة رجالي", "لبس رياضي رجالي", "شنطة رجالي"];
const ABAYA_COUNTRIES = new Set(["SA", "AE", "KW", "QA", "BH", "OM"]);

export interface SheinPerson {
  gender?: string | null;
  role?: string | null;
}

/**
 * كلمات من ملف العميل لما قايمته ومخزنه مافيهمش حاجة SHEIN بتبيعها (بقالة بس): على حسب النوع والدور والبلد، وأي
 * حد بيته. من غير نوع معروف = حاجات البيت بس.
 */
export function profileTerms(person: SheinPerson, country: string): string[] {
  const wear = person.gender === "female"
    ? (ABAYA_COUNTRIES.has(country) ? ["عباية", ...WOMEN_TERMS] : WOMEN_TERMS)
    : person.gender === "male" ? MEN_TERMS : [];
  const kids = person.role === "mother" || person.role === "father" ? ["ملابس أطفال"] : [];
  const out: string[] = [];
  for (let i = 0; i < Math.max(wear.length, HOME_TERMS.length); i++) {
    if (wear[i]) out.push(wear[i]);
    if (HOME_TERMS[i]) out.push(HOME_TERMS[i]);
    if (kids[i]) out.push(kids[i]);
  }
  return out;
}

/** نفس القايمة بتبدأ من مكان تاني كل يوم (ومن مكان تاني لكل عميل)، فزيارة بكرة غير النهارده. نقي. */
export function rotateDaily<T>(list: readonly T[], userId: string, now: number, step = 2): T[] {
  if (!list.length) return [];
  const seed = [...userId].reduce((n, c) => (n + c.charCodeAt(0)) % 997, 0);
  const at = (Math.floor(now / 86_400_000) * step + seed) % list.length;
  return [...list.slice(at), ...list.slice(0, at)];
}

/** فئة لوحة SHEIN اللي يتوجّه ليها: لينك اللوحة بيتختار بالفئة (zad_affiliate_offers.category). */
export function sheinCategory(term: string): string {
  return /ميكب|مكياج|عطر|كريم|بشره|شعر|اظافر|beauty|makeup/.test(normalizeTerm(term)) ? "beauty" : "fashion_home";
}

export interface HitLike {
  title?: unknown;
  url?: unknown;
  snippet?: unknown;
}

export interface SheinCandidate {
  pageUrl: string;
  title: string;
  price: number | null;
  currency: string | null;
}

/** عنوان المنتج من عنوان النتيجة: من غير ذيل «| SHEIN …». فاضي أو عام = null. */
export function sheinTitle(raw: unknown): string | null {
  const t = String(raw ?? "").replace(/\s+/g, " ").split(/\s[|–—-]\s(?=[^|–—-]*shein)/i)[0].trim();
  if (t.length < 3 || /^(shein|شي ?ان)[^\p{L}\p{N}]*$/iu.test(t)) return null;
  return t.slice(0, 120);
}

const CURRENCY: Array<[string, string]> = [
  ["SAR", "SAR|ر\\.?\\s?س|ريال"],
  ["EGP", "EGP|E£|ج\\.?\\s?م|جنيه"],
  ["AED", "AED|د\\.?\\s?إ|درهم"],
];

/** سعر مكتوب فعلاً في النص بعملة معروفة. من غيره null: مفيش سعر بيتخمّن. */
export function sheinPriceIn(text: string): { price: number; currency: string } | null {
  const norm = text.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660)).replace(/٫/g, ".");
  for (const [code, words] of CURRENCY) {
    const m = new RegExp(`(\\d{1,5}(?:[.,]\\d{1,2})?)\\s*(?:${words})|(?:${words})\\s*(\\d{1,5}(?:[.,]\\d{1,2})?)`, "iu").exec(norm);
    const n = Number((m?.[1] ?? m?.[2] ?? "").replace(",", "."));
    if (m && Number.isFinite(n) && n > 0 && n < 100_000) return { price: n, currency: code };
  }
  return null;
}

/** نتايج البحث ⇒ منتجات (صفحة منتج حقيقية وعنوان)، من غير تكرار. */
export function parseSheinHits(hits: readonly HitLike[] | null | undefined, max = SHEIN_PER_QUERY): SheinCandidate[] {
  const out: SheinCandidate[] = [];
  const seen = new Set<string>();
  for (const h of hits ?? []) {
    const pageUrl = sheinProductPage(h?.url);
    const title = sheinTitle(h?.title);
    if (!pageUrl || !title || seen.has(pageUrl)) continue;
    seen.add(pageUrl);
    const price = sheinPriceIn(`${h.title ?? ""} ${h.snippet ?? ""}`);
    out.push({ pageUrl, title, price: price?.price ?? null, currency: price?.currency ?? null });
    if (out.length >= max) break;
  }
  return out;
}

/** صورة بتاعة المنتج مش لوجو ولا صورة عامة. */
export function productImage(url: string | null): string | null {
  return url && !/logo|favicon|placeholder|default|sprite/i.test(url) ? url : null;
}

export interface SheinRow {
  user_id: string;
  page_url: string;
  title: string;
  image_url: string | null;
  price: number | null;
  currency: string | null;
  category: string;
  signal: SheinSignal;
  found_at: string;
  expires_at: string;
}

export interface DiscoverDeps {
  /** web_search في zad-core-intelligence. فشل = []. */
  search: (query: string, country: string) => Promise<HitLike[]>;
  /** og:image من صفحة المنتج. فشل = null. */
  preview: (pageUrl: string) => Promise<string | null>;
  /** صورة احتياطية (مثلاً Unsplash) لو صفحة المنتج مارجعتش صورة صالحة. */
  fallbackImage?: (query: string, title: string) => Promise<string | null>;
  now: () => number;
}

/**
 * الكلمات ⇒ صفوف جاهزة للحفظ. بحث وصور بالتوازي، وأي فشل مفرد بيتخطّاه.
 * البحث نادراً ما بيرجّع صفحة منتج من SHEIN، فالأماكن الفاضية بتتملي من [ideas]: كلمة العميل نفسها («مفارش سرير») بصورة
 * توضيحية ومن غير سعر، ولينكها لينك اللوحة زي أي صف.
 */
export async function discoverSheinRows(userId: string, country: string, queries: readonly SheinQuery[], deps: DiscoverDeps, ideas: readonly SheinQuery[] = []): Promise<SheinRow[]> {
  const found = await Promise.all(queries.map(async (q) => {
    const hits = await deps.search(`${q.term} SHEIN site:shein.com`, country).catch(() => []);
    const items = parseSheinHits(hits);
    // Numbers only: which of search or the product-page shape is losing the picks.
    console.log(`[sheinPicks] signal=${q.signal} hits=${hits.length} product_pages=${items.length}`);
    return { q, items };
  }));
  const chosen: Array<{ q: SheinQuery; c: SheinCandidate }> = [];
  const seen = new Set<string>();
  for (let round = 0; round < SHEIN_PER_QUERY && chosen.length < SHEIN_MAX_PICKS; round++) {
    for (const f of found) {
      const c = f.items[round];
      if (!c || seen.has(c.pageUrl) || chosen.length >= SHEIN_MAX_PICKS) continue;
      seen.add(c.pageUrl);
      chosen.push({ q: f.q, c });
    }
  }
  const answered = new Set(chosen.map(({ q }) => q.term));
  for (const q of ideas) {
    if (chosen.length >= SHEIN_MAX_PICKS) break;
    if (answered.has(q.term)) continue;
    const pageUrl = `https://ar.shein.com/pdsearch/${encodeURIComponent(q.term).slice(0, 400)}/`;
    chosen.push({ q, c: { pageUrl, title: q.term, price: null, currency: null } });
  }
  const now = deps.now();
  const images = await Promise.all(chosen.map(async ({ q, c }) => {
    const direct = sheinProductPage(c.pageUrl) ? productImage(await deps.preview(c.pageUrl).catch(() => null)) : null;
    if (direct) return direct;
    if (!deps.fallbackImage) return null;
    return productImage(await deps.fallbackImage(q.term, c.title).catch(() => null));
  }));
  return chosen.map(({ q, c }, i) => ({
    user_id: userId,
    page_url: c.pageUrl,
    title: c.title,
    image_url: images[i],
    price: c.price,
    currency: c.currency,
    category: sheinCategory(q.term),
    signal: q.signal,
    found_at: new Date(now).toISOString(),
    expires_at: new Date(now + SHEIN_PICK_DAYS * 86_400_000).toISOString(),
  }));
}

/** إشارات العميل. أي قراية فاشلة = إشارتها فاضية. */
export async function loadSheinSignals(sb: SupabaseClient, userId: string, country: string, now = Date.now()): Promise<SheinSignals> {
  const soft = async <T>(run: () => PromiseLike<T>, empty: T): Promise<T> => {
    try {
      return await run();
    } catch {
      return empty;
    }
  };
  const family = await soft(() => householdFamilyId(sb, userId), null);
  const [shopping, state, affinities, person] = await Promise.all([
    soft(async () => {
      const { data } = await sb.from("zad_shopping_list").select("item_name").or(householdFilter(userId, family)).eq("is_purchased", false).limit(20);
      return ((data ?? []) as Array<{ item_name: string | null }>).map((r) => String(r.item_name ?? ""));
    }, [] as string[]),
    soft(async () => {
      const { data } = await sb.from("zad_home_state").select("state").eq("user_id", userId).maybeSingle();
      return runningOutNames((data as { state?: unknown } | null)?.state);
    }, [] as string[]),
    soft(() => loadAffinity(sb, userId, now), [] as Affinity[]),
    soft(async () => {
      const [{ data: cp }, { data: acct }] = await Promise.all([
        sb.from("zad_customer_profile").select("gender,household_role").eq("user_id", userId).maybeSingle(),
        sb.from("zad_users").select("gender").eq("id", userId).maybeSingle(),
      ]);
      const c = cp as { gender?: string | null; household_role?: string | null } | null;
      return { gender: c?.gender ?? (acct as { gender?: string | null } | null)?.gender, role: c?.household_role };
    }, {} as SheinPerson),
  ]);
  const today = new Date(now).toISOString().slice(0, 10);
  // مواسم الأطفال بره (kidsCount = 0): حاجات الأطفال بتتعرض للأهل من قايمتهم، مش من موسم.
  const season = upcomingCalendarSeasons(country, today, 30, 0).flatMap((s) => s.needs);
  const daily = (list: string[]) => rotateDaily(list, userId, now);
  return {
    shopping: daily(shopping),
    needed: daily(state),
    liked: daily(likedTerms(affinities, 5)),
    season: daily(season),
    // مش كتالوج ثابت: من ملفه، وبتلف كل يوم. السبب اللي بيتعرض للعميل «trending».
    trending: daily(profileTerms(person, country)),
    affinities,
  };
}

export interface RefreshDeps extends DiscoverDeps {}

export type RefreshResult = { ok: true; refreshed: boolean; count?: number; skipped?: string };

/**
 * يجدّد منتجات العميل مرة كل ٢٠ ساعة بالكتير (وحد يومي في zad_rate_take). تركيا وحساب الطفل وبلد مالوش لينك لوحة = مفيش
 * بحث أصلاً. بيرجّع refreshed=true لما اتحفظ حاجة جديدة.
 */
export async function refreshSheinPicks(sb: SupabaseClient, userId: string, deps: RefreshDeps): Promise<RefreshResult> {
  const skip = (why: string): RefreshResult => {
    console.log(`[sheinPicks] skipped: ${why}`);
    return { ok: true, refreshed: false, skipped: why };
  };
  try {
    const { data: user } = await sb.from("zad_users").select("country").eq("id", userId).maybeSingle();
    const country = String((user as { country?: string | null } | null)?.country ?? "").trim().toUpperCase();
    if (country === "TR") return skip("tr");
    // مايعرفش هو طفل؟ مايدوّرش (فشل القراية = مقفول).
    const { data: minor, error: minorErr } = await sb.rpc("zad_is_minor_user", { p_who: userId });
    if (minorErr || minor !== false) return skip("minor");
    // مفيش لينك لوحة شغال لبلده = مفيش حاجة تتعرض، فمفيش بحث.
    const { data: offers } = await sb.from("zad_affiliate_offers").select("id").eq("is_active", true)
      .or(`target_countries.cs.{${country || "ALL"}},target_countries.cs.{ALL}`).limit(1);
    if (!offers?.length) {
      console.warn(`[sheinPicks] skipped: no active offer in zad_affiliate_offers for country=${country || "ALL"}`);
      return skip("no_link");
    }
    const { data: last } = await sb.from("zad_shein_member_picks").select("found_at").eq("user_id", userId)
      .order("found_at", { ascending: false }).limit(1).maybeSingle();
    const lastAt = Date.parse(String((last as { found_at?: string } | null)?.found_at ?? ""));
    if (Number.isFinite(lastAt) && deps.now() - lastAt < SHEIN_REFRESH_HOURS * 3_600_000) return skip("fresh");
    const { data: rate } = await sb.rpc("zad_rate_take", { p_user: userId, p_bucket: "shein_refresh", p_per_minute: 2, p_per_day: 3 });
    if ((rate as { ok?: boolean } | null)?.ok === false) return skip("rate");

    const signals = await loadSheinSignals(sb, userId, country, deps.now());
    const queries = sheinQueries(signals);
    if (!queries.length) return skip("no_signals");
    const rows = await discoverSheinRows(userId, country, queries, deps, sheinQueries(signals, SHEIN_MAX_PICKS, 4));
    if (!rows.length) return skip("nothing_found");
    const { error } = await sb.from("zad_shein_member_picks").upsert(rows, { onConflict: "user_id,page_url" });
    if (error) {
      console.error("[sheinPicks] save failed:", error.message);
      return skip("save_failed");
    }
    await sb.from("zad_shein_member_picks").delete().eq("user_id", userId).lt("expires_at", new Date(deps.now()).toISOString());
    return { ok: true, refreshed: true, count: rows.length };
  } catch (e) {
    console.error("[sheinPicks] refresh failed:", (e as Error).message);
    return skip("error");
  }
}

/** التركيب الحقيقي: بحث core-intelligence وصورة الصفحة واحتياطي Unsplash. */
export function liveRefreshDeps(callCore: (action: string, payload: unknown, userId: string) => Promise<any>, userId: string): RefreshDeps {
  return {
    search: async (query, country) => {
      const res = await callCore("web_search", { query, country }, userId);
      return Array.isArray(res?.results) ? res.results : [];
    },
    preview: (pageUrl) => fetchPreviewImage(pageUrl),
    fallbackImage: async (query, title) => {
      const res = await callCore("unsplash_image", { query, title }, userId);
      return typeof res?.url === "string" ? res.url : null;
    },
    now: Date.now,
  };
}

/** آخر تحديث لمنتجات العميل أقدم من ٢٠ ساعة (أو مفيش). التطبيق بيطلب التجديد مرة في التشغيلة لو true. */
export async function sheinRefreshDue(sb: SupabaseClient, userId: string, now: number): Promise<boolean> {
  try {
    const { data } = await sb.from("zad_shein_member_picks").select("found_at").eq("user_id", userId)
      .order("found_at", { ascending: false }).limit(1).maybeSingle();
    const at = Date.parse(String((data as { found_at?: string } | null)?.found_at ?? ""));
    return !Number.isFinite(at) || now - at >= SHEIN_REFRESH_HOURS * 3_600_000;
  } catch {
    return false;
  }
}

/**
 * رد أكشن shein_picks للتطبيق: منتجات العميل (لو refresh بيجدّدها الأول) بلينك اللوحة، أو لينك المنتج لو التجربة شغالة.
 * page_url مابيخرجش. ok:false = التطبيق يرجع للـRPC.
 */
export async function sheinPicksResponse(
  sb: SupabaseClient, userId: string, opts: { refresh: boolean }, deps: RefreshDeps, env?: Env,
): Promise<Record<string, unknown>> {
  const refresh = opts.refresh ? await refreshSheinPicks(sb, userId, deps) : null;
  const { data, error } = await sb.rpc("zad_shein_picks_for", { p_user: userId, p_limit: 10 });
  const answer = data as { ok?: boolean; items?: unknown } | null;
  if (error || answer?.ok !== true || !Array.isArray(answer.items)) return { ok: false };
  return {
    ok: true,
    items: withProductLinks(answer.items as Array<Record<string, unknown>>, env),
    due: opts.refresh ? false : await sheinRefreshDue(sb, userId, deps.now()),
    refreshed: refresh?.refreshed === true,
  };
}
