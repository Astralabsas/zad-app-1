// 4.25 + 4.27: سطر هادي للعيلة (مين يعرف) وسطر الجمهور (بيوت زيك). خلف ZAD_AWARE، على كرون الساعة جنب awareWiring.
// بيعدّي من pushToDevice. «قيل» = صف في zad_attention_sends بقناة `aware:<key>` و critical=true (زي awareWiring). مابينفّذش حاجة.
// 4.25: ملاحظات رخيصة عن الطفل (موعد غير طبي في ٢٤ ساعة، رصيد أقل من الحد اليومي) بتروح للي whoTell يحدده. من غير بيانات صحة ولا عنوان موعد.
// 4.27: سعر المستخدم نفسه أعلى بوضوح من وسيط ٣ بيوت أو أكتر (crowdFloor + crowdPattern)؛ القراية من zad_crowd_price_index فالقاصر والصحة والمقفّلين برّه.
// المسؤول من zad_relative_care (مقبول)، ولو مفيش فالأهل.
// shortcut: ساعات الهدوء من zad_users.sleep_* بس، والرصيد المنخفض بيتكرر أسبوعياً.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Member, type Note, whoTell } from "../_shared/whoTell.ts";
import { crowdPattern, type Pattern } from "../_shared/crowdPattern.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { homeMap, medianOf, withoutOutliers } from "./crowdFloor.ts";
import { hourIn, isPrivateAppointmentKind, pickBackupMember } from "./awareWiring.ts";
export { pickBackupMember };
import { quietWindowOf } from "./shared.ts";
import { accountsOfPart, activeAccountsOfPart, type RunPart } from "./dailyBrain.ts";
import { allPages } from "../_shared/allPages.ts";

export const crowdRestockEnabled = (
  get: (k: string) => string | undefined = (k) => Deno.env.get(k),
): boolean => get("ZAD_CROWD_RESTOCK") === "1";

const DAY = 86_400_000;
const nf = (n: number) => String(Math.round(n)).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

export type FamRow = { id: string; family_id: string; user_id: string | null; role: string | null; alias: string | null; member_kind: string | null; birth_year: number | null; balance: number | null; daily_limit: number | null };

export function roleOf(m: FamRow, year: number): Member["role"] {
  const k = (m.member_kind ?? "").toLowerCase();
  if (k === "child" || k === "teen") return k;
  if (m.role === "parent" || m.role === "head" || m.role === "admin" || m.role === "owner") return "parent";
  const age = m.birth_year ? year - m.birth_year : null;
  if (age != null && age < 13) return "child";
  if (age != null && age < 18) return "teen";
  return m.role === "child" ? "child" : "adult";
}

export type ApptRow = { for_person: string | null; kind: string | null };

/** ملاحظات العيلة: [{about, text, kind}] — بس عن child/teen. */
export function familyNotes(ms: FamRow[], appts: ApptRow[], year: number): Array<{ about: string; text: string; note: Note; low?: boolean }> {
  const out: Array<{ about: string; text: string; note: Note; low?: boolean }> = [];
  for (const m of ms) {
    const r = roleOf(m, year), name = (m.alias ?? "").trim();
    if ((r !== "child" && r !== "teen") || !name) continue;
    // الموعد الطبي أو الخاص بره: ممكن يكشف صحة.
    if (appts.some((a) => (a.for_person ?? "").trim().toLowerCase() === name.toLowerCase() && !isPrivateAppointmentKind(a.kind))) {
      out.push({ about: m.id, text: `${name}: فيه موعد النهارده أو بكرة.`, note: { aboutId: m.id, kind: "schedule", urgency: 0.5, private: false } });
    }
    if (Number(m.daily_limit) > 0 && Number(m.balance) < Number(m.daily_limit)) {
      out.push({ about: m.id, text: `رصيد ${name} أقل من مصروف يوم.`, note: { aboutId: m.id, kind: "money", urgency: 0.4, private: false }, low: true });
    }
  }
  return out;
}

/** recipientMemberId -> سطور (من غير الشخص نفسه). */
/** care: alias (lowercase) -> user_id of the accepted responsible (zad_relative_care). No row = the parents. */
export function routeNotes(ms: FamRow[], notes: ReturnType<typeof familyNotes>, year: number, care: Map<string, string> = new Map()): Map<string, string[]> {
  const parents = ms.filter((p) => roleOf(p, year) === "parent").map((p) => p.id);
  const members: Member[] = ms.map((m) => {
    const resp = ms.find((p) => p.user_id && p.user_id === care.get((m.alias ?? "").trim().toLowerCase()))?.id;
    return { id: m.id, role: roleOf(m, year), caregiverIds: resp ? [resp] : parents, sharesWith: [] };
  });
  const byRecipient = new Map<string, string[]>();
  for (const n of notes) for (const r of whoTell(n.note, members)) {
    if (r === n.about) continue;
    byRecipient.set(r, [...(byRecipient.get(r) ?? []), n.text]);
  }
  return byRecipient;
}

/** 4.27: سطر واحد لو أغلى سعر عند المستخدم أعلى بوضوح من وسيط الجمهور. بيرجّع null لو مفيش. مفيش هوية بيت في الناتج. */
export function crowdLine(own: Array<{ item_name: string; price: number }>, patterns: Pattern[]): { key: string; text: string } | null {
  let best: { key: string; text: string; ratio: number } | null = null;
  const by = new Map<string, number[]>();
  for (const o of own) { const k = o.item_name.trim().toLowerCase(); by.set(k, [...(by.get(k) ?? []), o.price]); }
  for (const p of patterns) {
    const mine = medianOf(by.get(p.key) ?? []);
    if (mine == null || p.median <= 0) continue;
    const ratio = mine / p.median;
    if (ratio >= 1.25 && mine > p.p75 && (!best || ratio > best.ratio)) {
      best = { key: `crowd:${p.key}`.slice(0, 40), ratio, text: `بيوت زيك في مدينتك بتشتري ${p.key} بحوالي ${nf(p.median)}.` };
    }
  }
  return best && { key: best.key, text: best.text };
}

export interface CrowdRestockRow {
  item_key?: string | null;
  item_name?: string | null;
  store_key?: string | null;
  store_name?: string | null;
  in_stock?: boolean | null;
  householdId?: string | null;
  household_id?: string | null;
  user_id?: string | null;
  households?: number | null;
  price?: number | null;
  baseline_price?: number | null;
  item_category?: string | null;
  category?: string | null;
  is_medicine?: boolean | null;
}

const HEALTH_CATEGORY_RE =
  /health|medicine|pharmacy|medical|صيدلي|دوا|دواء|ادوية|أدوية|علاج|مسكن|مضاد|فيتامين|مزمن|ضغط الدم|سكري|انسولين/i;
const HEALTH_ITEM_RE =
  /medicine|pharmacy|صيدلي|دواء|ادوية|أدوية|علاج|مسكن|مضاد|فيتامين|انسولين|بنادول|كونكور/i;

function normRestockText(raw: unknown): string {
  return String(raw ?? "")
    .trim()
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/\s+/g, " ");
}

/**
 * 7.3: تنبيه توفر صنف ناقص عند العميل أو نزول سعره عند الجيران.
 * خصوصية صارمة: حد أدنى ٣ بيوت مختلفة (minHomes >= 3)، ومن غير أي بيانات صحة أو أدوية أو هوية بيت.
 */
export function crowdRestockLine(
  restockRows: readonly CrowdRestockRow[],
  ownLowStockNames: readonly string[],
  minHomes = 3,
): { key: string; text: string } | null {
  const floor = Math.max(3, Math.floor(Number.isFinite(minHomes) ? minHomes : 3));
  const ownKeys = [...new Set(ownLowStockNames.map(normRestockText).filter((k) => k.length >= 2 && !HEALTH_ITEM_RE.test(k)))];
  if (ownKeys.length === 0 || restockRows.length === 0) return null;

  type Bucket = {
    itemKey: string;
    itemLabel: string;
    storeLabel: string;
    homes: Set<string>;
    hasIndividualIds: boolean;
    declaredHomes: number;
    priced: Array<{ price: number; baseline: number | null }>;
  };

  const buckets = new Map<string, Bucket>();

  for (const r of restockRows) {
    if (r.in_stock === false || r.is_medicine === true) continue;
    const cat = String(r.item_category ?? r.category ?? "").trim();
    if (cat && HEALTH_CATEGORY_RE.test(cat)) continue;

    const rawItem = String(r.item_name ?? r.item_key ?? "").trim();
    const itemNorm = normRestockText(rawItem);
    if (itemNorm.length < 2 || HEALTH_ITEM_RE.test(itemNorm)) continue;

    const matchesOwn = ownKeys.some((o) => o === itemNorm || itemNorm.includes(o) || o.includes(itemNorm));
    if (!matchesOwn) continue;

    const rawStore = String(r.store_name ?? r.store_key ?? "").trim();
    const storeNorm = normRestockText(rawStore);
    const bucketKey = `${itemNorm}::${storeNorm}`;

    let bucket = buckets.get(bucketKey);
    if (!bucket) {
      bucket = {
        itemKey: itemNorm,
        itemLabel: rawItem,
        storeLabel: rawStore,
        homes: new Set<string>(),
        hasIndividualIds: false,
        declaredHomes: 0,
        priced: [],
      };
      buckets.set(bucketKey, bucket);
    }

    const hhId = String(r.householdId ?? r.household_id ?? r.user_id ?? "").trim();
    if (hhId) {
      bucket.hasIndividualIds = true;
      bucket.homes.add(hhId);
    } else if (typeof r.households === "number" && Number.isFinite(r.households)) {
      bucket.declaredHomes = Math.max(bucket.declaredHomes, Math.floor(r.households));
    }

    const p = Number(r.price);
    const b = r.baseline_price != null ? Number(r.baseline_price) : NaN;
    if (Number.isFinite(p) && p > 0) {
      bucket.priced.push({ price: p, baseline: Number.isFinite(b) && b > 0 ? b : null });
    }
  }

  let best: { key: string; text: string; dropScore: number; homes: number } | null = null;
  for (const b of buckets.values()) {
    const distinctHomes = b.hasIndividualIds ? b.homes.size : b.declaredHomes;
    if (distinctHomes < floor) continue;

    const cleanPriced = withoutOutliers(b.priced);
    const medPrice = cleanPriced.length ? medianOf(cleanPriced.map((x) => x.price)) : null;
    const baselines = cleanPriced.map((x) => x.baseline).filter((x): x is number => x !== null);
    const medBaseline = baselines.length ? medianOf(baselines) : null;
    const isPriceDrop = medPrice !== null && medBaseline !== null && medPrice <= medBaseline * 0.9;
    const dropScore = isPriceDrop && medBaseline ? (medBaseline - medPrice!) / medBaseline : 0;

    let text: string;
    if (b.storeLabel && isPriceDrop && medPrice !== null) {
      text = `${b.itemLabel} متوفر في ${b.storeLabel} بسعر أقل من المعتاد (حوالي ${nf(medPrice)}).`;
    } else if (b.storeLabel && medPrice !== null) {
      text = `${b.itemLabel} متوفر في ${b.storeLabel} بحوالي ${nf(medPrice)} حسب بلاغات بيوت في منطقتك.`;
    } else if (b.storeLabel) {
      text = `${b.itemLabel} رجع يتوفر في ${b.storeLabel} حسب بلاغات بيوت في منطقتك.`;
    } else {
      text = `${b.itemLabel} رجع يتوفر حسب بلاغات بيوت في منطقتك.`;
    }

    if (
      !best ||
      dropScore > best.dropScore ||
      (dropScore === best.dropScore && distinctHomes > best.homes)
    ) {
      best = {
        key: `crowd:restock:${b.itemKey}`.slice(0, 55),
        text,
        dropScore,
        homes: distinctHomes,
      };
    }
  }

  return best ? { key: best.key, text: best.text } : null;
}

export type FamPush = (userId: string, title: string, body: string) => Promise<string>;

export async function allowedNow(sb: SupabaseClient, uid: string, now: Date): Promise<boolean> {
  const { data: u } = await sb.from("zad_users").select("timezone,sleep_bed,sleep_wake").eq("id", uid).maybeSingle();
  const r = u as { timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
  const w = quietWindowOf(r?.sleep_bed, r?.sleep_wake), h = hourIn(r?.timezone || "Africa/Cairo", now);
  return w.start > w.end ? !(h >= w.start || h < w.end) : !(h >= w.start && h < w.end);
}

export async function runFamilyAware(sb: SupabaseClient, push: FamPush, now: Date = new Date(), run: RunPart = {}) {
  const today = now.toISOString().slice(0, 10), week = `${today.slice(0, 4)}w${Math.floor(now.getTime() / (7 * DAY))}`;
  let sent = 0, skipped = 0;
  const said = async (uid: string, prefix: string, hours: number) => {
    const { data } = await sb.from("zad_attention_sends").select("channel").eq("user_id", uid).like("channel", `${prefix}%`).gte("sent_at", new Date(now.getTime() - hours * 3_600_000).toISOString()).limit(1);
    return (data ?? []).length > 0;
  };
  const mark = (uid: string, key: string) => sb.from("zad_attention_sends").insert({ user_id: uid, channel: `aware:${key}`, critical: true });

  // ── 4.25 ──
  const { data: mrows } = await allPages<FamRow>((from, to) =>
    sb.from("family_members").select("id,family_id,user_id,role,alias,member_kind,birth_year,balance,daily_limit").not("family_id", "is", null).order("id").range(from, to)
  );
  const fams = new Map<string, FamRow[]>();
  for (const m of (mrows ?? []) as FamRow[]) fams.set(m.family_id, [...(fams.get(m.family_id) ?? []), m]);
  // The run is sliced by family, so a family is never split. `fams` keeps every family for the minor guard below.
  for (const famId of accountsOfPart([...fams.keys()], run.part, run.parts)) {
    const ms = fams.get(famId)!;
    if (ms.length < 2) continue;
    try {
      const uids = ms.map((m) => m.user_id).filter((x): x is string => !!x);
      const { data: ap } = await sb.from("zad_appointments").select("for_person,kind").in("user_id", uids).eq("status", "upcoming").gte("starts_at", now.toISOString()).lte("starts_at", new Date(now.getTime() + DAY).toISOString()).limit(50);
      // المسؤول اللي رب الأسرة حدده ووافق (zad_relative_care) بيتقدّم على الأهل كلهم.
      const { data: rc } = await sb.from("zad_relative_care").select("person_key,responsible_id").in("owner_id", uids).eq("status", "accepted").limit(100);
      const care = new Map(((rc ?? []) as { person_key: string; responsible_id: string }[]).map((r) => [r.person_key, r.responsible_id]));
      const routed = routeNotes(ms, familyNotes(ms, (ap ?? []) as ApptRow[], now.getUTCFullYear()), now.getUTCFullYear(), care);
      for (const [rid, lines] of routed) {
        const uid = ms.find((m) => m.id === rid)?.user_id;
        if (!uid || await said(uid, "aware:fam:", 20) || !(await allowedNow(sb, uid, now))) { skipped++; continue; }
        let body = [...new Set(lines)];
        if (body.some((l) => l.startsWith("رصيد")) && await said(uid, "aware:famlow:", 24 * 7)) body = body.filter((l) => !l.startsWith("رصيد"));
        if (!body.length) { skipped++; continue; }
        if ((await push(uid, "زاد", body.join("\n"))) === "sent") {
          await mark(uid, `fam:${today}`);
          if (lines.some((l) => l.startsWith("رصيد"))) await mark(uid, `famlow:${week}`);
          sent++;
        } else skipped++;
      }
    } catch (e) { console.error("[aware:fam] failed:", (e as Error).message); skipped++; }
  }

  // ── 4.27 ──
  try {
    const ids = await activeAccountsOfPart(sb, run);
    const { data: oo } = await sb.from("zad_crowd_optouts").select("user_id").in("user_id", ids.length ? ids : ["00000000-0000-0000-0000-000000000000"]);
    const out = new Set(((oo ?? []) as { user_id: string }[]).map((r) => r.user_id));
    for (const uid of ids) {
      if (out.has(uid)) continue; // اللي قفل المشاركة مابياخدش من الجمهور كمان
      try {
        if (await said(uid, "aware:crowd:", 24 * 7) || await said(uid, "aware:", 20)) continue;
        // حارس القاصر: القاصر مابيتبعتلوش تنبيهات جمهور أو تسوّق.
        const memberRows = [...fams.values()].flat();
        const myMem = memberRows.find((m) => m.user_id === uid);
        const myRole = myMem ? roleOf(myMem, now.getUTCFullYear()) : null;
        if (myRole === "child" || myRole === "teen" || await isMinorAccount(sb, uid, myMem?.role)) continue;

        const { data: mine } = await sb.from("zad_crowd_price_index").select("item_name,price,location").eq("user_id", uid).gte("timestamp", new Date(now.getTime() - 30 * DAY).toISOString()).limit(200);
        const own = ((mine ?? []) as Array<{ item_name: string; price: number; location: string | null }>).filter((r) => Number(r.price) > 0);
        const loc = own.find((r) => r.location)?.location;

        let pushedForUser = false;
        if (own.length && loc) {
          const names = [...new Set(own.map((r) => r.item_name))].slice(0, 20);
          const { data: oth } = await sb.from("zad_crowd_price_index").select("item_name,price,user_id").in("item_name", names).eq("location", loc).neq("user_id", uid).gte("timestamp", new Date(now.getTime() - 60 * DAY).toISOString()).limit(1000);
          const rows = withoutOutliers((oth ?? []) as Array<{ item_name: string; price: number; user_id: string | null }>).filter((r) => r.user_id);
          const homes = await homeMap(sb, rows.map((r) => r.user_id!));
          const pats = crowdPattern(rows.map((r) => ({ householdId: homes.get(r.user_id!) ?? r.user_id!, key: r.item_name.trim().toLowerCase(), value: Number(r.price) })), 3);
          const line = crowdLine(own, pats);
          if (line && await allowedNow(sb, uid, now)) {
            if ((await push(uid, "زاد", line.text)) === "sent") {
              await mark(uid, line.key);
              sent++;
              pushedForUser = true;
            } else {
              skipped++;
              pushedForUser = true;
            }
          }
        }

        // 7.3: تنبيه توفر النواقص / نزول السعر عند الجيران (خلف ZAD_CROWD_RESTOCK، من غير بيانات صحة/قاصر).
        if (!pushedForUser && crowdRestockEnabled()) {
          const [uRowRes, famId] = await Promise.all([
            sb.from("zad_users").select("country").eq("id", uid).maybeSingle(),
            householdFamilyId(sb, uid),
          ]);
          const country = String((uRowRes.data as { country?: string | null } | null)?.country ?? "").trim().toUpperCase();
          const [shopRes, invRes] = await Promise.all([
            sb.from("zad_shopping_list").select("item_name,user_id,family_id,is_purchased").or(householdFilter(uid, famId)).eq("is_purchased", false).limit(40),
            sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold,restock_mode,user_id,family_id").or(householdFilter(uid, famId)).limit(60),
          ]);
          const belongs = (r: { user_id?: string | null; family_id?: string | null }) =>
            r.user_id === uid || (Boolean(famId) && r.family_id === famId);
          const lowNames: string[] = [];
          for (const s of (shopRes.data ?? []) as Array<{ item_name?: string | null; user_id?: string | null; family_id?: string | null; is_purchased?: boolean | null }>) {
            if (belongs(s) && s.is_purchased !== true && s.item_name) lowNames.push(s.item_name);
          }
          for (const inv of (invRes.data ?? []) as Array<{ item_name?: string | null; quantity?: number | null; low_stock_threshold?: number | null; restock_mode?: string | null; user_id?: string | null; family_id?: string | null }>) {
            if (!belongs(inv) || inv.restock_mode === "occasional" || !inv.item_name) continue;
            const qty = Number(inv.quantity ?? 0);
            const thr = inv.low_stock_threshold != null ? Number(inv.low_stock_threshold) : 0;
            if (qty <= Math.max(0, thr)) lowNames.push(inv.item_name);
          }
          if (lowNames.length) {
            const since14 = new Date(now.getTime() - 14 * DAY).toISOString();
            const [priceRes, obsRes] = await Promise.all([
              sb.from("zad_crowd_price_index")
                .select("item_name,store_name,price,user_id,location,item_category,timestamp")
                .neq("user_id", uid)
                .gte("timestamp", since14)
                .limit(500),
              /^[A-Z]{2}$/.test(country)
                ? sb.from("zad_restock_observations")
                  .select("item_key,store_key,in_stock,observed_at,country")
                  .eq("country", country)
                  .eq("in_stock", true)
                  .gte("observed_at", since14)
                  .limit(500)
                : Promise.resolve({ data: [] }),
            ]);
            const priceRows = withoutOutliers(
              ((priceRes.data ?? []) as Array<{
                item_name: string | null;
                store_name: string | null;
                price: number | null;
                user_id: string | null;
                location?: string | null;
                item_category?: string | null;
              }>).filter((r) => Boolean(r.user_id) && (!loc || !r.location || r.location === loc)),
            );
            const homes = await homeMap(sb, priceRows.map((r) => r.user_id!));
            const obsMap = new Map<string, boolean>();
            for (const o of (obsRes.data ?? []) as Array<{ item_key?: string | null; store_key?: string | null; in_stock?: boolean | null }>) {
              const k = `${normRestockText(o.item_key)}::${normRestockText(o.store_key)}`;
              obsMap.set(k, o.in_stock !== false);
            }
            const ownPriceByItem = new Map<string, number>();
            for (const o of own) {
              const k = normRestockText(o.item_name);
              if (!ownPriceByItem.has(k)) ownPriceByItem.set(k, Number(o.price));
            }
            const restockRows: CrowdRestockRow[] = priceRows.map((r) => {
              const itemKey = normRestockText(r.item_name);
              const storeKey = normRestockText(r.store_name);
              const obsKey = `${itemKey}::${storeKey}`;
              const inStock = obsMap.has(obsKey) ? obsMap.get(obsKey)! : true;
              return {
                item_name: r.item_name,
                store_name: r.store_name,
                in_stock: inStock,
                householdId: homes.get(r.user_id!) ?? r.user_id!,
                price: r.price != null ? Number(r.price) : null,
                baseline_price: ownPriceByItem.get(itemKey) ?? null,
                item_category: r.item_category ?? null,
              };
            });
            const restock = crowdRestockLine(restockRows, lowNames, 3);
            if (restock && await allowedNow(sb, uid, now)) {
              if ((await push(uid, "زاد", restock.text)) === "sent") {
                await mark(uid, restock.key);
                sent++;
              } else skipped++;
            }
          }
        }
      } catch (e) { console.error("[aware:crowd] user failed:", (e as Error).message); skipped++; }
    }
  } catch (e) { console.error("[aware:crowd] failed:", (e as Error).message); }
  return { sent, skipped };
}
