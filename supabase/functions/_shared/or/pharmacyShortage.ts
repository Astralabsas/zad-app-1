// E10: تنبيه «دواء قرب يخلص + أقرب صيدلية». دوال خالصة من غير شبكة (القرار والنص وترتيب الأماكن). الجلب والكتابة في zad-pharmacy-shortage.
// مدخلات الحساب بنفس منطق describeReorder في zad-brain/pharmacyReorderTool.ts (restockQty = remaining_quantity، dosesTakenSince = 0)
// عشان الرقمين مايختلفوش. الإشعار لصاحب الصف بس (user_id)، مفيش مشاركة عيلة، والنص مابيقولش لمين الدوا.
import { isQuietHourIn, type QuietWindow } from "../../zad-brain/shared.ts";
import { daysOfSupply, doseSize, type PharmacyStockInput, shouldReorder } from "./pharmacyStock.ts";

export const MAX_MEDS_IN_NOTE = 3;
export const DAILY_PHARMACY_CAP = 1;
/** عمر الموقع المقبول بالأيام (زي zad_restock_alert_candidates). بيتطبق في الـRPC. */
export const LOCATION_FRESH_DAYS = 14;

export interface PharmacyItemRow {
  id: string;
  name: string;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose?: number | null;
}

export interface ShortMed {
  id: string;
  name: string;
  days: number;
  /** false = مش معروف الجرعة كام وحدة: days للترتيب بس ومابتتقالش. */
  daysKnown: boolean;
}

export type ShortagePlan =
  | { decision: "none" | "quiet" | "capped"; meds: ShortMed[] }
  | { decision: "send"; meds: ShortMed[] };

/** نفس بناء المدخلات في describeReorder. null = مفيش رصيد متسجل. */
export function toStockInput(r: PharmacyItemRow): PharmacyStockInput | null {
  if (r.remaining_quantity === null || r.remaining_quantity === undefined || !Number.isFinite(Number(r.remaining_quantity))) return null;
  const times = Number(r.daily_dose_count ?? 0);
  return {
    restockQty: Math.max(0, Number(r.remaining_quantity)),
    dosesTakenSince: 0,
    unitsPerDose: doseSize(r.units_per_dose).units,
    timesPerDay: Number.isFinite(times) && times > 0 ? times : 0,
  };
}

export function planPharmacyShortage(a: {
  items: readonly PharmacyItemRow[];
  /** الساعة المحلية للمستخدم (٠-٢٣). */
  localHour: number;
  quiet: QuietWindow;
  sentTodayCount: number;
  cap?: number;
}): ShortagePlan {
  const short: ShortMed[] = [];
  for (const r of a.items) {
    const input = toStockInput(r);
    if (!input || !shouldReorder(input)) continue;
    const days = daysOfSupply(input);
    if (days === null) continue;
    short.push({ id: r.id, name: r.name.trim(), days, daysKnown: days <= 0 || doseSize(r.units_per_dose).known });
  }
  short.sort((x, y) => x.days - y.days || x.name.localeCompare(y.name));
  const meds = short.slice(0, MAX_MEDS_IN_NOTE);
  if (meds.length === 0) return { decision: "none", meds };
  if ((Number(a.sentTodayCount) || 0) >= (a.cap ?? DAILY_PHARMACY_CAP)) return { decision: "capped", meds };
  if (isQuietHourIn(a.localHour, a.quiet)) return { decision: "quiet", meds };
  return { decision: "send", meds };
}

export interface PlaceLike {
  name: string;
  lat: number;
  lon: number;
  distance_meters?: number;
}

export interface NearPharmacy {
  name: string;
  meters: number;
}

function haversineM(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const h = Math.sin(rad(lat2 - lat1) / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lon2 - lon1) / 2) ** 2;
  return Math.round(2 * 6_371_000 * Math.asin(Math.sqrt(h)));
}

/** أقرب n بالمسافة من (lat, lon) المحسوبة هنا من إحداثيات المكان، مش من distance_meters المتخزنة (الكاش بشبكة ١١٠م). */
export function pickNearestPharmacies(places: readonly PlaceLike[], lat: number, lon: number, n = 2): NearPharmacy[] {
  const out: NearPharmacy[] = [];
  for (const p of places) {
    if (!p?.name?.trim() || !Number.isFinite(p.lat) || !Number.isFinite(p.lon)) continue;
    out.push({ name: p.name.trim(), meters: haversineM(lat, lon, p.lat, p.lon) });
  }
  out.sort((a, b) => a.meters - b.meters || a.name.localeCompare(b.name));
  return out.slice(0, Math.max(0, n));
}

function daysText(days: number): string {
  const n = Math.ceil(days);
  return n <= 0 ? "خلص على حسابي" : `هيخلص بعد ${n} يوم`;
}

export const SHORTAGE_TITLE = "دواءك قرب يخلص";

/** الصيدلية مش مضمونة تظهر: nearest = null لو مفيش مكان أو الموقع مش فريش. */
export function shortageMessage(meds: readonly ShortMed[], nearest: NearPharmacy | null): string {
  const first = meds.slice(0, MAX_MEDS_IN_NOTE).map((m) => `${m.name} ${m.daysKnown ? daysText(m.days) : "قرب يخلص، ومش معروف بيكفي كام يوم"}.`).join(" ");
  // الرصيد صفر من عدّ الجرعات: يمكن جاب علبة ومابلّغش، فالسؤال أصدق من «هيخلص النهارده» كل كام يوم.
  const ask = meds.some((m) => m.days <= 0) ? " لو جبت جديد قولّي العدد وأنا أظبطه." : "";
  if (!nearest) return first + ask;
  return `${first}${ask} أقرب صيدلية: ${nearest.name} على بعد ${nearest.meters} متر.`;
}

export function shortageDedupeKey(itemId: string, nowMs: number): string {
  return `pharmacy_short:${itemId}:${new Date(nowMs).toISOString().slice(0, 10)}`;
}

export const TRAVEL_MEDICINE_TITLE = "دواك في السفر";
/** ثابت: كفاية وروشتة، وفرق توقيت الإنسولين سؤال للدكتور. مفيش جرعة ولا بديل. */
export const TRAVEL_MEDICINE_MESSAGE =
  "خد معاك دوا يكفّي السفرية وزيادة، ومعاك الروشتة. لو بتاخد إنسولين وفيه فرق توقيت، اسأل دكتورك على المواعيد.";
