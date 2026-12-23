// رادار الصيدليات (بند ٥١). مصادر المواعيد والتليفون بالترتيب اللي قرره المالك:
//   ١) المواقع الرسمية للسلاسل (PHARMACY_CHAINS، robots.txt ثم متصفح Apify، من غير بروكسي، كاش ٢٤ ساعة).
//   ٢) OpenStreetMap (بيتخزن).
//   ٣) Google ساعة الطلب بس، بحصة يومية للتطبيق كله ولكل حساب. مابيتخزنش منه حاجة غير place_id.
// من غير معلومة: open = null والموبايل بيقول «المواعيد غير محددة». مابنقولش «متوفر»: الإشارات بتاريخ أسبوعها.
import type { GoogleHoursPlace } from "./googlePlaces.ts";
import { authorizeGoogleSpend, type BudgetStore, pgBudgetStore } from "../_shared/budgetGuard.ts";

/** أيام الأسبوع من الاتنين (0) للحد (6)؛ كل يوم فترات بالدقايق، والنهاية ممكن تعدّي ١٤٤٠ (لبعد نص الليل). */
export type Week = Array<Array<[number, number]>>;

const DAYS = ["mo", "tu", "we", "th", "fr", "sa", "su"];

function minutes(hhmm: string): number | null {
  const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm);
  if (!m) return null;
  const h = Number(m[1]), min = Number(m[2]);
  return h <= 48 && min < 60 ? h * 60 + min : null;
}

function daySet(spec: string): number[] | null {
  const out: number[] = [];
  for (const part of spec.toLowerCase().split(",")) {
    if (part === "ph") continue;
    const [a, b] = part.split("-");
    const from = DAYS.indexOf(a), to = b === undefined ? from : DAYS.indexOf(b);
    if (from < 0 || to < 0) return null;
    for (let d = from;; d = (d + 1) % 7) {
      out.push(d);
      if (d === to) break;
    }
  }
  return out;
}

/** الجزء الشائع من صيغة opening_hours. أي حاجة تانية = null (مش معروف)، مابنخمنش. */
export function parseOpeningHours(raw: unknown): Week | null {
  if (typeof raw !== "string" || !raw.trim()) return null;
  const text = raw.trim();
  if (text === "24/7") return DAYS.map(() => [[0, 1440]] as Array<[number, number]>);
  const week: Week = DAYS.map(() => []);
  let applied = false;
  for (const piece of text.split(";")) {
    const rule = piece.trim().replace(/\s*([-,])\s*/g, "$1");
    if (!rule) continue;
    const m = /^(?:((?:(?:mo|tu|we|th|fr|sa|su|ph)(?:-(?:mo|tu|we|th|fr|sa|su))?,?)+)\s+)?(.+)$/i.exec(rule);
    if (!m) return null;
    const days = m[1] ? daySet(m[1].replace(/,$/, "")) : [0, 1, 2, 3, 4, 5, 6];
    if (days === null) return null;
    if (days.length === 0) continue; // «PH off»: مانعرفش العطلات الرسمية.
    const body = m[2].trim().toLowerCase();
    let spans: Array<[number, number]> = [];
    if (body === "24/7" || body === "00:00-24:00") spans = [[0, 1440]];
    else if (body !== "off" && body !== "closed") {
      for (const range of body.split(",")) {
        const [a, b] = range.split("-");
        const from = minutes(a ?? ""), to = minutes(b ?? "");
        if (from === null || to === null || from >= 1440) return null;
        spans.push([from, to <= from ? to + 1440 : to]);
      }
    }
    for (const d of days) week[d] = spans;
    applied = true;
  }
  return applied ? week : null;
}

export function openAt(week: Week, day: number, minute: number): boolean {
  const today = week[day] ?? [];
  const before = week[(day + 6) % 7] ?? [];
  return today.some(([a, b]) => minute >= a && minute < b) || before.some(([, b]) => b > 1440 && minute < b - 1440);
}

export function alwaysOpen(week: Week): boolean {
  return week.length === 7 && week.every((d) => d.length === 1 && d[0][0] === 0 && d[0][1] >= 1440);
}

const clock = (m: number) => `${String(Math.floor(m / 60) % 24).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;

/** فترات النهارده «09:00-23:00»، أو "" لو مقفولة طول اليوم. */
export function todayText(week: Week, day: number): string {
  return (week[day] ?? []).map(([a, b]) => `${clock(a)}-${b === 1440 ? "24:00" : clock(b)}`).join(", ");
}

export function metres(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const a = Math.sin(rad(lat2 - lat1) / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lon2 - lon1) / 2) ** 2;
  return Math.round(2 * 6_371_000 * Math.asin(Math.sqrt(a)));
}

function plain(name: string): string {
  return name.toLowerCase().replace(/[ً-ْـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي")
    .replace(/صيدليات|صيدليه|صيدلي|pharmacies|pharmacy|دكتور|د\./g, " ").replace(/(^|\s)ال/g, "$1")
    .replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

function sameName(a: string, b: string): boolean {
  const x = plain(a), y = plain(b);
  return x.length > 1 && y.length > 1 && (x.includes(y) || y.includes(x));
}

// ── OpenStreetMap ───────────────────────────────────────────────────────────

export interface BasePharmacy {
  name: string;
  lat: number;
  lon: number;
  phone: string | null;
  week: Week | null;
}

export function overpassQuery(lat: number, lon: number, radius: number): string {
  return `[out:json][timeout:15];(nwr["amenity"="pharmacy"](around:${radius},${lat},${lon}););out center 60;`;
}

function cleanPhone(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const first = raw.split(/[;,/]/)[0].replace(/[^\d+]/g, "");
  return first.replace(/\D/g, "").length >= 4 && first.length <= 20 ? first : null;
}

export function parseOverpass(raw: unknown): BasePharmacy[] {
  const elements = (raw as { elements?: unknown })?.elements;
  if (!Array.isArray(elements)) return [];
  const out: BasePharmacy[] = [];
  for (const e of elements) {
    const tags = (e?.tags ?? {}) as Record<string, unknown>;
    const name = String(tags["name:ar"] ?? tags.name ?? "").trim();
    const lat = Number(e?.lat ?? e?.center?.lat), lon = Number(e?.lon ?? e?.center?.lon);
    if (!name || !Number.isFinite(lat) || !Number.isFinite(lon)) continue;
    out.push({
      name,
      lat,
      lon,
      phone: cleanPhone(tags.phone ?? tags["contact:phone"] ?? tags["contact:mobile"]),
      week: parseOpeningHours(tags.opening_hours),
    });
  }
  return out;
}

// ── المواقع الرسمية للسلاسل ──────────────────────────────────────────────────

export interface PharmacyChain {
  id: string;
  /** أسماء السلسلة زي ما بتظهر على الخريطة. */
  names: string[];
  /** صفحة الفروع على موقع السلسلة نفسه. */
  page: string;
}

/**
 * فاضية عن قصد: سلسلة تتضاف بس بعد ما `pharmacy_chain_probe` يلاقي فروع بمواعيدها في صفحتها (schema.org).
 * القياس (٤/١٢): al-dawaa وlifepharmacy بيرجعوا 403، asterpharmacy بيمنع البوتات، العزبي من غير مواعيد منشورة.
 */
export const PHARMACY_CHAINS: PharmacyChain[] = [];

export interface ChainBranch {
  chain: string;
  lat: number;
  lon: number;
  phone: string | null;
  week: Week | null;
  url: string;
}

const SCHEMA_DAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"];

function specWeek(spec: unknown): Week | null {
  const rows = Array.isArray(spec) ? spec : spec ? [spec] : [];
  const week: Week = DAYS.map(() => []);
  let any = false;
  for (const row of rows as Array<Record<string, unknown>>) {
    const from = minutes(String(row?.opens ?? "").slice(0, 5)), to = minutes(String(row?.closes ?? "").slice(0, 5));
    if (from === null || to === null) continue;
    for (const d of [row.dayOfWeek].flat()) {
      const day = SCHEMA_DAYS.indexOf(String(d).toLowerCase().replace(/^.*schema\.org\//, ""));
      if (day < 0) continue;
      week[day] = [...week[day], [from, from === 0 && to === 1439 ? 1440 : to <= from ? to + 1440 : to]];
      any = true;
    }
  }
  return any ? week : null;
}

/** الفروع من بيانات schema.org (JSON-LD) في الصفحة. فرع من غير إحداثيات مابيتحسبش. */
export function chainBranchesFrom(html: string, chain: PharmacyChain): ChainBranch[] {
  const out: ChainBranch[] = [];
  const walk = (node: unknown) => {
    if (Array.isArray(node)) return node.forEach(walk);
    if (!node || typeof node !== "object") return;
    const o = node as Record<string, unknown>;
    const type = [o["@type"]].flat().join(" ");
    const geo = o.geo as { latitude?: unknown; longitude?: unknown } | undefined;
    const lat = Number(geo?.latitude), lon = Number(geo?.longitude);
    if (/Pharmacy|LocalBusiness|Store|MedicalBusiness/.test(type) && Number.isFinite(lat) && Number.isFinite(lon)) {
      const text = [o.openingHours].flat().filter((v) => typeof v === "string").join("; ");
      out.push({
        chain: chain.id,
        lat,
        lon,
        phone: cleanPhone(o.telephone),
        week: specWeek(o.openingHoursSpecification) ?? parseOpeningHours(text),
        url: chain.page,
      });
    }
    Object.values(o).forEach(walk);
  };
  for (const m of html.matchAll(/<script[^>]*type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi)) {
    try {
      walk(JSON.parse(m[1]));
    } catch {
      // كتلة مكسورة: نسيبها.
    }
  }
  return out;
}

// ── التجميع ─────────────────────────────────────────────────────────────────

export type HoursSource = "official" | "osm" | "google";

export interface RadarPharmacy {
  name: string;
  lat: number;
  lon: number;
  distance_meters: number;
  phone: string | null;
  phone_source: HoursSource | null;
  open: boolean | null;
  open24: boolean;
  today: string;
  hours_source: HoursSource | null;
  source_url: string | null;
  place_id: string | null;
  name_from_google: boolean;
  signals: Array<{ kind: string; week: string }>;
}

function entry(
  b: { name: string; lat: number; lon: number },
  from: { lat: number; lon: number },
): RadarPharmacy {
  return {
    name: b.name,
    lat: b.lat,
    lon: b.lon,
    distance_meters: metres(from.lat, from.lon, b.lat, b.lon),
    phone: null,
    phone_source: null,
    open: null,
    open24: false,
    today: "",
    hours_source: null,
    source_url: null,
    place_id: null,
    name_from_google: false,
    signals: [],
  };
}

function addHours(p: RadarPharmacy, week: Week, source: HoursSource, at: { day: number; minute: number }) {
  p.open = openAt(week, at.day, at.minute);
  p.open24 = alwaysOpen(week);
  p.today = todayText(week, at.day);
  p.hours_source = source;
}

function addPhone(p: RadarPharmacy, phone: string | null, source: HoursSource) {
  if (!p.phone && phone) {
    p.phone = phone;
    p.phone_source = source;
  }
}

export function mergePharmacies(
  here: { lat: number; lon: number },
  at: { day: number; minute: number },
  chains: PharmacyChain[],
  branches: ChainBranch[],
  osm: BasePharmacy[],
): RadarPharmacy[] {
  return osm.map((o) => {
    const p = entry(o, here);
    const chain = chains.find((c) => c.names.some((n) => sameName(o.name, n)));
    const branch = chain && branches.filter((b) => b.chain === chain.id && metres(o.lat, o.lon, b.lat, b.lon) <= 250)
      .sort((x, y) => metres(o.lat, o.lon, x.lat, x.lon) - metres(o.lat, o.lon, y.lat, y.lon))[0];
    if (branch) {
      if (branch.week) {
        addHours(p, branch.week, "official", at);
        p.source_url = branch.url;
      }
      addPhone(p, branch.phone, "official");
    }
    if (p.hours_source === null && o.week) addHours(p, o.week, "osm", at);
    addPhone(p, o.phone, "osm");
    return p;
  });
}

/** Google بيكمّل الناقص بس، وصيدلية مش في القايمة بتتضاف باسمها (للعرض ده بس). */
export function mergeGoogle(
  here: { lat: number; lon: number },
  at: { day: number; minute: number },
  list: RadarPharmacy[],
  google: GoogleHoursPlace[],
): RadarPharmacy[] {
  const out = [...list];
  for (const g of google) {
    let p = out.find((x) => {
      const d = metres(x.lat, x.lon, g.lat, g.lon);
      return d <= 60 || (d <= 150 && sameName(x.name, g.name));
    });
    if (!p) {
      p = entry(g, here);
      p.name_from_google = true;
      out.push(p);
    }
    p.place_id = g.place_id;
    if (p.hours_source === null && (g.week || g.openNow !== null)) {
      if (g.week) addHours(p, g.week, "google", at);
      else p.hours_source = "google";
      // openNow من Google أدق من حسابنا (فيه الأعياد).
      if (g.openNow !== null) p.open = g.openNow;
    }
    addPhone(p, g.phone, "google");
  }
  return out;
}

/** المفتوحة ٢٤ ساعة، بعدين المفتوحة، بعدين غير المعروفة، بعدين المقفولة؛ وجوه كل مجموعة الأقرب. */
export function sortPharmacies(list: RadarPharmacy[]): RadarPharmacy[] {
  const rank = (p: RadarPharmacy) => p.open === true ? (p.open24 ? 0 : 1) : p.open === null ? 2 : 3;
  return [...list].sort((a, b) => rank(a) - rank(b) || a.distance_meters - b.distance_meters);
}

/** نحتاج Google؟ قايمة قصيرة، أو أقرب تلاتة فيهم واحدة مواعيدها مش معروفة. */
export function needsGoogle(list: RadarPharmacy[]): boolean {
  const near = [...list].sort((a, b) => a.distance_meters - b.distance_meters).slice(0, 3);
  return near.length < 3 || near.some((p) => p.hours_source === null);
}

const SKIP_HOSTS = /(^|\.)(facebook|fb|instagram|tiktok|twitter|x|youtube|youtu|snapchat|threads|reddit|t|whatsapp|pinterest|amazon|shein|noon)\.[a-z.]+$/i;
const SUBSTITUTE = /بديل|بدائل|substitute|alternative|muadil|muadili|eşdeğer/i;

export interface WebResult {
  title: string;
  url: string;
}

/** نتايج بحث «اتصل اتأكد»: من غير سوشيال ولا متاجر، ومن غير أي صفحة بتقترح بديل. */
export function searchResults(hits: Array<{ title: string; url: string; snippet?: string }>, limit = 4): WebResult[] {
  const out: WebResult[] = [];
  for (const h of hits) {
    let host = "";
    try {
      host = new URL(h.url).hostname;
    } catch {
      continue;
    }
    if (!h.url.startsWith("https://") || SKIP_HOSTS.test(host) || SUBSTITUTE.test(`${h.title} ${h.snippet ?? ""}`)) continue;
    out.push({ title: h.title.slice(0, 160), url: h.url });
    if (out.length >= limit) break;
  }
  return out;
}

// ── الطلب ───────────────────────────────────────────────────────────────────

export const GOOGLE_HOURS_APP_DAILY = 30;
export const GOOGLE_HOURS_USER_DAILY = 3;
const OSM_TTL_MS = 7 * 24 * 3600_000;
const CITY_TTL_MS = 30 * 24 * 3600_000;
const SEARCH_TTL_MS = 24 * 3600_000;
export const CHAIN_TTL_MS = 24 * 3600_000;

export interface RadarDeps {
  fetch: typeof fetch;
  cacheGet(key: string, ttlMs: number): Promise<Record<string, unknown> | null>;
  cacheSet(key: string, action: string, value: Record<string, unknown>): Promise<void>;
  rpc(fn: string, args: Record<string, unknown>): Promise<{ data: unknown; error: unknown }>;
  /** null = Google مش متظبط أو فشل. */
  googleHours(lat: number, lon: number, radius: number): Promise<GoogleHoursPlace[] | null>;
  /** المدينة من نقطة، "" لو مش معروفة. */
  reverseCity(lat: number, lon: number): Promise<string>;
  /** صيدليات بأسماء من مزوّد بيتخزن (LocationIQ)، لما OSM مايرجّعش. */
  fallbackList(lat: number, lon: number, radius: number): Promise<BasePharmacy[]>;
  search(query: string): Promise<Array<{ title: string; url: string; snippet?: string }>>;
  chains: PharmacyChain[];
  /** صفحة سلسلة بعد robots.txt، أو null. */
  renderChainPage(chain: PharmacyChain): Promise<string | null>;
  background(work: Promise<unknown>): void;
  /** Optional Google budget store (defaults to pgBudgetStore over deps.rpc, fail-closed). */
  budgetStore?: BudgetStore | null;
  /** False when no Google Places API keys are configured; skips quota + paid budget reservation. */
  hasGoogleKeys?: boolean;
}

export interface RadarInput {
  lat: number;
  lon: number;
  radius: number;
  day: number;
  minute: number;
  medicine: string;
  search: boolean;
}

export function readRadarInput(payload: unknown): RadarInput | null {
  const p = (payload ?? {}) as Record<string, unknown>;
  const lat = p.lat, lon = p.lon, day = p.day, minute = p.minute;
  if (typeof lat !== "number" || typeof lon !== "number" || Math.abs(lat) > 90 || Math.abs(lon) > 180) return null;
  if (!Number.isInteger(day) || !Number.isInteger(minute)) return null;
  if ((day as number) < 0 || (day as number) > 6 || (minute as number) < 0 || (minute as number) >= 1440) return null;
  const radius = typeof p.radius_meters === "number" ? p.radius_meters : 3000;
  return {
    lat: Math.round(lat * 1000) / 1000,
    lon: Math.round(lon * 1000) / 1000,
    radius: Math.round(Math.min(Math.max(radius, 500), 10_000)),
    day: day as number,
    minute: minute as number,
    medicine: typeof p.medicine === "string" ? p.medicine.trim().replace(/\s+/g, " ").slice(0, 60) : "",
    search: p.search === true,
  };
}

async function osmPharmacies(deps: RadarDeps, q: RadarInput): Promise<BasePharmacy[]> {
  const key = `pharmacy_osm:${q.lat}:${q.lon}:${q.radius}`;
  const cached = await deps.cacheGet(key, OSM_TTL_MS);
  if (cached && Array.isArray(cached.stores)) return cached.stores as BasePharmacy[];
  try {
    const res = await deps.fetch("https://overpass-api.de/api/interpreter", {
      method: "POST",
      headers: { "User-Agent": "Zad/1.0 (family app)", "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ data: overpassQuery(q.lat, q.lon, q.radius) }),
      signal: AbortSignal.timeout(20_000),
    });
    if (!res.ok) {
      await res.body?.cancel();
      console.error(`[pharmacy-radar] overpass HTTP ${res.status}`);
      return [];
    }
    const stores = parseOverpass(await res.json());
    if (stores.length > 0) await deps.cacheSet(key, "pharmacy_radar", { stores });
    return stores;
  } catch (e) {
    console.error("[pharmacy-radar] overpass failed:", (e as Error).message);
    return [];
  }
}

/** من الكاش بس (مايعطّلش الطلب)؛ المنتهي بيتحدّث في الخلفية. */
async function chainBranches(deps: RadarDeps): Promise<ChainBranch[]> {
  const out: ChainBranch[] = [];
  for (const chain of deps.chains) {
    const key = `pharmacy_chain:${chain.id}`;
    const cached = await deps.cacheGet(key, CHAIN_TTL_MS);
    if (cached) {
      out.push(...(cached.branches as ChainBranch[] ?? []));
      continue;
    }
    deps.background((async () => {
      const html = await deps.renderChainPage(chain);
      // الفشل بيتخزن فاضي: محاولة واحدة في اليوم، مش مع كل طلب.
      await deps.cacheSet(key, "pharmacy_chain", { branches: html ? chainBranchesFrom(html, chain) : [] });
    })().catch((e) => console.error("[pharmacy-radar] chain refresh:", chain.id, (e as Error).message)));
  }
  return out;
}

async function cityOf(deps: RadarDeps, lat: number, lon: number): Promise<string> {
  const key = `rev_city:${lat.toFixed(2)}:${lon.toFixed(2)}`;
  const cached = await deps.cacheGet(key, CITY_TTL_MS);
  if (cached && typeof cached.city === "string") return cached.city;
  const city = await deps.reverseCity(lat, lon);
  if (city) await deps.cacheSet(key, "pharmacy_radar", { city });
  return city;
}

async function take(deps: RadarDeps, bucket: string, limit: number, userId: string, userLimit: number): Promise<boolean> {
  const { data, error } = await deps.rpc("zad_places_quota_take", {
    p_bucket: bucket, p_limit: limit, p_user: userId, p_user_limit: userLimit,
  });
  return !error && data === true;
}

export async function pharmacyRadar(deps: RadarDeps, userId: string, q: RadarInput): Promise<Record<string, unknown>> {
  const here = { lat: q.lat, lon: q.lon };
  const at = { day: q.day, minute: q.minute };
  const [osm, branches, city] = await Promise.all([osmPharmacies(deps, q), chainBranches(deps), cityOf(deps, q.lat, q.lon)]);
  const base = osm.length > 0 ? osm : await deps.fallbackList(q.lat, q.lon, q.radius);
  let list = mergePharmacies(here, at, deps.chains, branches, base);
  if (
    deps.hasGoogleKeys !== false &&
    needsGoogle(list) &&
    await take(deps, "hours", GOOGLE_HOURS_APP_DAILY, userId, GOOGLE_HOURS_USER_DAILY)
  ) {
    const budget = await authorizeGoogleSpend(
      deps.budgetStore !== undefined ? deps.budgetStore : pgBudgetStore({ rpc: deps.rpc }, userId),
      {
        bucket: "google_pharmacy_paid",
        adGate: { tier: "free", familyCare: { feature: "pharmacy_radar", text: q.medicine } },
      },
    );
    if (budget.allowed) {
      const google = await deps.googleHours(q.lat, q.lon, q.radius);
      if (google) list = mergeGoogle(here, at, list, google);
    }
  }
  list = sortPharmacies(list).slice(0, 25);

  let sightings: unknown[] = [];
  if (city) {
    const { data, error } = await deps.rpc("zad_pharmacy_signals_read", {
      p_city: city,
      p_names: list.map((p) => p.name),
      p_place_ids: list.map((p) => p.place_id),
      p_medicine: q.medicine || null,
    });
    if (error) console.error("[pharmacy-radar] signals read failed");
    const read = (data ?? {}) as { matches?: Array<{ i: number; kind: string; week: string }>; medicine?: unknown[] };
    for (const m of read.matches ?? []) list[m.i]?.signals.push({ kind: m.kind, week: m.week });
    sightings = read.medicine ?? [];
  }

  let web: WebResult[] = [];
  if (q.search && q.medicine.length >= 3 && city) {
    const key = `pharmacy_search:${plain(city)}:${plain(q.medicine)}`;
    const cached = await deps.cacheGet(key, SEARCH_TTL_MS);
    if (cached && Array.isArray(cached.web)) web = cached.web as WebResult[];
    else if (await take(deps, "search", 200, userId, 10)) {
      web = searchResults(await deps.search(`"${q.medicine}" صيدلية ${city}`));
      await deps.cacheSet(key, "pharmacy_radar", { web });
    }
  }

  return { ok: true, city, pharmacies: list, sightings, web };
}

export interface SignalInput {
  kind: "found" | "open" | "visited";
  pharmacy: string;
  lat: number;
  lon: number;
  medicine: string | null;
  placeId: string | null;
  nameFromGoogle: boolean;
}

export function readSignalInput(payload: unknown): SignalInput | null {
  const p = (payload ?? {}) as Record<string, unknown>;
  const kind = p.kind;
  const pharmacy = typeof p.pharmacy === "string" ? p.pharmacy.trim().slice(0, 80) : "";
  const lat = p.lat, lon = p.lon;
  if (kind !== "found" && kind !== "open" && kind !== "visited") return null;
  if (!pharmacy || typeof lat !== "number" || typeof lon !== "number" || Math.abs(lat) > 90 || Math.abs(lon) > 180) return null;
  return {
    kind,
    pharmacy,
    lat,
    lon,
    medicine: typeof p.medicine === "string" && p.medicine.trim() ? p.medicine.trim().slice(0, 80) : null,
    placeId: typeof p.place_id === "string" ? p.place_id.slice(0, 200) : null,
    nameFromGoogle: p.name_from_google === true,
  };
}

/** الموافقة الأول: من غيرها مابنسألش حتى عن المدينة. */
export async function pharmacySignal(deps: RadarDeps, userId: string, s: SignalInput): Promise<Record<string, unknown>> {
  const { data: sharing, error } = await deps.rpc("zad_pharmacy_sharing_service", { p_user: userId });
  if (error) return { ok: false, reason: "unavailable" };
  if (sharing !== true) return { ok: false, reason: "not_sharing" };
  const city = await cityOf(deps, s.lat, s.lon);
  if (!city) return { ok: false, reason: "no_city" };
  const saved = await deps.rpc("zad_pharmacy_signal_service", {
    p_user: userId,
    p_kind: s.kind,
    p_pharmacy: s.pharmacy,
    p_city: city,
    p_medicine: s.medicine,
    p_place_id: s.placeId,
    // اسم من Google أو من وصول (نقطة الجيوفنس ممكن تكون من خرايطه): هاش بس.
    p_keep_name: s.kind !== "visited" && !s.nameFromGoogle,
  });
  if (saved.error) return { ok: false, reason: "unavailable" };
  return saved.data as Record<string, unknown>;
}
