// zad-pharmacy-shortage — E10: كرون يومي بيبعت «دواءك قرب يخلص + أقرب صيدلية» في مركز الإشعارات (bot_push).
// الحارس: هيدر X-Pharmacy-Shortage-Cron-Secret (verify_jwt = false زي zad-restock-alerts). القرار والنص في _shared/or/pharmacyShortage.ts.
// مابيكتبش غير app_notifications (والكاش ai_response_cache لقوايم الصيدليات من OpenStreetMap).
// وبند ٥١: تذكير الدوا لمن بدأ رحلة. الإشعار لصاحب الأدوية بس.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { secretMatches } from "../_shared/cronSecret.ts";
import {
  type PharmacyItemRow,
  pickNearestPharmacies,
  planPharmacyShortage,
  SHORTAGE_TITLE,
  shortageDedupeKey,
  shortageMessage,
  TRAVEL_MEDICINE_MESSAGE,
  TRAVEL_MEDICINE_TITLE,
} from "../_shared/or/pharmacyShortage.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "../zad-brain/shared.ts";
import { runMedicineTasks, type TaskRow } from "./medicineTasks.ts";
import { type BasePharmacy, overpassQuery, parseOverpass } from "../zad-core-intelligence/pharmacyRadar.ts";
import { wordFor } from "../_shared/notifyWording.ts";

interface Candidate {
  user_id: string;
  tz: string;
  sleep_bed: string | null;
  sleep_wake: string | null;
  sent_today: number;
  lat: number | null;
  lon: number | null;
  items: PharmacyItemRow[];
}

// deno-lint-ignore no-explicit-any
type Sb = any;
const RADIUS = 3000;
const POI_TTL_MS = 7 * 24 * 60 * 60 * 1000;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

// OpenStreetMap بس: الاسم بيتكتب في الإشعار والمهمة، وشروط Places مابتسمحش بتخزين اسم من Google.
async function nearbyPharmacies(sb: Sb, lat: number, lon: number): Promise<BasePharmacy[]> {
  const latGrid = Math.round(lat * 1000) / 1000;
  const lonGrid = Math.round(lon * 1000) / 1000;
  const cacheKey = `pharmacy_osm:${latGrid}:${lonGrid}:${RADIUS}`;
  try {
    const { data } = await sb.from("ai_response_cache").select("response, created_at").eq("cache_key", cacheKey).maybeSingle();
    if (data?.created_at && Date.now() - new Date(data.created_at).getTime() < POI_TTL_MS) {
      const stores = (data.response as { stores?: BasePharmacy[] })?.stores;
      if (Array.isArray(stores)) return stores;
    }
  } catch (e) {
    console.error("[pharmacy-shortage] cache read:", (e as Error).message);
  }
  let stores: BasePharmacy[] = [];
  try {
    const res = await fetch("https://overpass-api.de/api/interpreter", {
      method: "POST",
      headers: { "User-Agent": "Zad/1.0 (family app)", "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ data: overpassQuery(latGrid, lonGrid, RADIUS) }),
      signal: AbortSignal.timeout(20_000),
    });
    if (res.ok) stores = parseOverpass(await res.json());
    else await res.body?.cancel();
  } catch (e) {
    console.error("[pharmacy-shortage] overpass:", (e as Error).message);
  }
  if (stores.length === 0) return [];
  try {
    await sb.from("ai_response_cache").upsert({
      cache_key: cacheKey, action: "pharmacy_radar", response: { stores }, created_at: new Date().toISOString(),
    });
  } catch (e) {
    console.error("[pharmacy-shortage] cache write:", (e as Error).message);
  }
  return stores;
}

interface Traveller {
  user_id: string;
  trip: string;
  sleep_bed: string | null;
  sleep_wake: string | null;
  tz: string;
}

/** بند ٥١: تذكير واحد لكل رحلة لمن عنده دوا. مفيش اسم دوا في النص. */
async function remindTravellers(sb: Sb, now: number): Promise<number> {
  const { data, error } = await sb.rpc("zad_travel_medicine_candidates", { p_limit: 200 });
  if (error) throw new Error(error.message);
  let sent = 0;
  for (const t of (data ?? []) as Traveller[]) {
    if (isQuietHourIn(localHourIn(t.tz, now), quietWindowOf(t.sleep_bed, t.sleep_wake))) continue;
    const note = await sb.from("app_notifications").insert({
      user_id: t.user_id,
      ...await wordFor(sb, t.user_id, TRAVEL_MEDICINE_TITLE, TRAVEL_MEDICINE_MESSAGE, []),
      bot_push: true,
      dedupe_key: `travel_medicine:${t.trip}`,
    });
    if (!note.error) sent++;
    else if (note.error.code !== "23505") console.error("[pharmacy-shortage] travel note:", note.error.message);
  }
  return sent;
}

Deno.serve(async (req) => {
  if (!(await secretMatches(req.headers.get("X-Pharmacy-Shortage-Cron-Secret"), "ZAD_PHARMACY_SHORTAGE_CRON_SECRET"))) {
    return json({ error: "unauthorized" }, 401);
  }
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await sb.rpc("zad_pharmacy_shortage_candidates", { p_limit: 500 });
  if (error) {
    console.error("[pharmacy-shortage] candidates:", error.message);
    return json({ error: "candidates_failed" }, 500);
  }
  const stats: Record<string, number> = { sent: 0 };
  const now = Date.now();
  for (const c of (data ?? []) as Candidate[]) {
    try {
      const plan = planPharmacyShortage({
        items: c.items ?? [],
        localHour: localHourIn(c.tz, now),
        quiet: quietWindowOf(c.sleep_bed, c.sleep_wake),
        sentTodayCount: Number(c.sent_today) || 0,
      });
      if (plan.decision !== "send") {
        stats[plan.decision] = (stats[plan.decision] ?? 0) + 1;
        continue;
      }
      let nearest = null;
      const lat = Number(c.lat), lon = Number(c.lon);
      if (c.lat !== null && c.lon !== null && Number.isFinite(lat) && Number.isFinite(lon)) {
        nearest = pickNearestPharmacies(await nearbyPharmacies(sb, lat, lon), lat, lon, 1)[0] ?? null;
      }
      const note = await sb.from("app_notifications").insert({
        user_id: c.user_id,
        ...await wordFor(sb, c.user_id, SHORTAGE_TITLE, shortageMessage(plan.meds, nearest), [...plan.meds.map((m) => m.name), nearest?.name ?? ""]),
        bot_push: true,
        dedupe_key: shortageDedupeKey(plan.meds[0].id, now),
      });
      if (note.error) {
        if (note.error.code === "23505") {
          stats.duplicate = (stats.duplicate ?? 0) + 1;
          continue;
        }
        throw new Error(note.error.message);
      }
      stats.sent++;
    } catch (e) {
      stats.failed = (stats.failed ?? 0) + 1;
      console.error("[pharmacy-shortage] household failed:", (e as Error).message);
    }
  }
  // سلسلة الدوا: مهمة لمسؤول واحد (السيرفر بيحدده)، بعد ما إشعارات E10 خلصت. فشلها مايوقعش E10.
  try {
    const tasks = await sb.rpc("zad_medicine_task_candidates", { p_limit: 200 });
    if (tasks.error) throw new Error(tasks.error.message);
    Object.assign(stats, await runMedicineTasks((tasks.data ?? []) as TaskRow[], {
      nowMs: now,
      nearby: (lat, lon) => nearbyPharmacies(sb, lat, lon),
      open: async (itemId, meta, message) => {
        const r = await sb.rpc("zad_medicine_task_open", { p_item: itemId, p_meta: meta, p_message: message });
        if (r.error) throw new Error(r.error.message);
        return r.data as { ok: boolean; duplicate?: boolean; reason?: string };
      },
      push: async (userId, title, message, dedupeKey) => {
        const n = await sb.from("app_notifications").insert({
          user_id: userId,
          ...await wordFor(sb, userId, title, message, []),
          bot_push: true,
          dedupe_key: dedupeKey,
        });
        if (n.error && n.error.code !== "23505") throw new Error(n.error.message);
      },
    }));
  } catch (e) {
    stats.task_scan_failed = 1;
    console.error("[pharmacy-shortage] medicine tasks:", (e as Error).message);
  }
  try {
    stats.travel = await remindTravellers(sb, now);
  } catch (e) {
    stats.travel_failed = 1;
    console.error("[pharmacy-shortage] travel:", (e as Error).message);
  }
  console.log("[pharmacy-shortage]", JSON.stringify(stats));
  return json({ ok: true, ...stats });
});
