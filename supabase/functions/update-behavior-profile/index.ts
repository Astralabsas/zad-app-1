// deno-lint-ignore-file
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.6";
import { secretMatches } from "../_shared/cronSecret.ts";
import { allPages } from "../_shared/allPages.ts";
import { accountsOfPart } from "../zad-brain/dailyBrain.ts";
import { observedWeeks } from "./profileMath.ts";
import { favoriteStores, householdRhythm, itemCycles, loadFactCycles, shoppingRhythm } from "./habits.ts";
import { PURCHASE_SOURCES, purchaseDaysByItem } from "../_shared/restockCycle.ts";
import { STAPLE_WINDOW_DAYS, stapleTraits } from "./staples.ts";
import {
  behaviourTraits,
  CONSUMPTION_WINDOW_DAYS,
  CONTEXT_WINDOW_DAYS,
  type EventContext,
  type Reading,
  SEASON_WINDOW_DAYS,
  type TwinTxn,
} from "./traits.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const supabaseKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const supabase = createClient(supabaseUrl, supabaseKey);

/** معاملات E33-2 (لحد ٥ صفحات، PostgREST بيقف عند ١٠٠٠ صف). null = القراية فشلت. */
async function twinHistory(userId: string): Promise<TwinTxn[] | null> {
  const since = new Date(Date.now() - SEASON_WINDOW_DAYS * 86_400_000).toISOString();
  const out: TwinTxn[] = [];
  for (let from = 0; from < 5000; from += 1000) {
    const { data, error } = await supabase.from("zad_transactions")
      .select("id,created_at,amount,category,merchant_name,title,is_expense,txn_kind")
      .eq("user_id", userId).gte("created_at", since).order("created_at", { ascending: false }).range(from, from + 999);
    if (error) return null;
    out.push(...(data ?? []) as TwinTxn[]);
    if ((data ?? []).length < 1000) break;
  }
  return out;
}

/** ختم السياق (zad_events.context) لأحداث الصرف بتاعة الحساب، بمفتاح id المعاملة (payload.row_id). null = القراية فشلت. */
async function contextHistory(userId: string): Promise<Map<string, EventContext> | null> {
  const since = new Date(Date.now() - CONTEXT_WINDOW_DAYS * 86_400_000).toISOString();
  const out = new Map<string, EventContext>();
  for (let from = 0; from < 5000; from += 1000) {
    const { data, error } = await supabase.from("zad_events")
      .select("row_id:payload->>row_id,context")
      .eq("user_id", userId).not("context", "is", null).gte("occurred_at", since)
      .order("occurred_at", { ascending: false }).range(from, from + 999);
    if (error) return null;
    for (const e of (data ?? []) as Array<{ row_id: string | null; context: EventContext | null }>) {
      if (e.row_id && e.context) out.set(e.row_id, e.context);
    }
    if ((data ?? []).length < 1000) break;
  }
  return out;
}

Deno.serve(async (req: Request) => {
  // verify_jwt = false والدالة شغالة بمفتاح الخدمة على كل العملاء — من غير الحارس ده أي
  // حد على النت كان يقدر يشغّلها (ويشوف user_id في `errors`). الكرون الوحيد اللي بيندهها
  // بيبعت سر العقل من الـvault (20260929220000)، نفس اللي brain-daily-analysis بيبعته.
  if (!(await secretMatches(req.headers.get("ZAD-PROACTIVE-CRON-SECRET"), "ZAD_PROACTIVE_CRON_SECRET"))) {
    return new Response(JSON.stringify({ error: "unauthorized" }), { status: 401, headers: { "Content-Type": "application/json" } });
  }
  try {
    // Get all active users: money (transactions) or the home alone (inventory observations, E33).
    // E33: حساب من غير معاملات لسه له سمات مش فلوس. القرايتين على صفحات: السقف ألف صف مش ألف حساب.
    const since = new Date(Date.now() - 90 * 24 * 60 * 60 * 1000).toISOString();
    const { data: users, error: userError } = await allPages<{ user_id: string | null }>((from, to) =>
      supabase.from("zad_transactions").select("user_id").gte("created_at", since).order("id").range(from, to));
    if (userError) throw userError;
    const { data: observers, error: observerError } = await allPages<{ user_id: string | null }>((from, to) =>
      supabase.from("zad_inventory_observations").select("user_id").gte("observed_at", since).order("id").range(from, to));
    if (observerError) throw observerError;
    const allIds = [...new Set([...users!, ...observers!].map(u => u.user_id).filter(Boolean))] as string[];
    // Each run of the cron takes its share of the accounts; a body without `part` (by hand) takes them all.
    const body = await req.json().catch(() => null);
    const userIds = accountsOfPart(allIds, body?.part, body?.parts);

    console.log(`[BehaviorProfile] Processing ${userIds.length} users`);

    let successCount = 0;
    const errors: Array<{ user_id: string; message: string }> = [];

    for (const userId of userIds) {
      // Get last 90 days of transactions
      const { data: txnRows, error: txnError } = await supabase
        .from("zad_transactions")
        .select("*")
        .eq("user_id", userId)
        .gte("created_at", new Date(Date.now() - 90 * 24 * 60 * 60 * 1000).toISOString())
        .limit(500);

      // قراية فشلت مش «من غير معاملات»: مانلمسش الحساب.
      if (txnError) {
        errors.push({ user_id: userId, message: txnError.message });
        continue;
      }
      const txns = txnRows ?? [];

      // Calculate avg_weekly_spending
      const totalSpent = txns.filter(t => t.is_expense).reduce((sum, t) => sum + (t.amount || 0), 0);
      // اللي اتشاف فعلاً، مش ٩٠ يوم ثابتين (profileMath.ts).
      const { data: firstTxn } = await supabase.from("zad_transactions").select("created_at")
        .eq("user_id", userId).order("created_at", { ascending: true }).limit(1).maybeSingle();
      const weeks = observedWeeks((firstTxn as { created_at?: string } | null)?.created_at);
      const avgWeeklySpending = totalSpent / weeks;

      // Calculate top_spending_categories
      const categoryTotals: Record<string, number> = {};
      txns.filter(t => t.is_expense).forEach(t => {
        const cat = t.category || "أخرى";
        categoryTotals[cat] = (categoryTotals[cat] || 0) + (t.amount || 0);
      });
      const topCategories = Object.entries(categoryTotals)
        .sort(([, a], [, b]) => b - a)
        .slice(0, 5)
        .map(([category, total]) => ({ category, total }));

      // Calculate spending_pattern_by_weekday
      const dowTotals: Record<number, { count: number; total: number }> = {};
      txns.filter(t => t.is_expense && t.created_at).forEach(t => {
        try {
          const day = new Date(t.created_at!).getDay();
          if (!dowTotals[day]) dowTotals[day] = { count: 0, total: 0 };
          dowTotals[day].count++;
          dowTotals[day].total += t.amount || 0;
        } catch { /* ignore parse errors */ }
      });
      const dayNames = ["الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"];
      const weekdayPattern: Record<string, number> = {};
      Object.entries(dowTotals).forEach(([day, data]) => {
        weekdayPattern[dayNames[parseInt(day)]] = Math.round(data.total / Math.max(1, data.count));
      });

      // Get subscription load
      const { data: subs } = await supabase
        .from("zad_subscriptions")
        .select("amount")
        .eq("user_id", userId);
      const subMonthly = (subs || []).reduce((sum, s) => sum + (s.amount || 0), 0);

      // الشريحة ٤ (habits.ts): المحلات، ومواعيد الشرا، ودورة كل صنف — بتوقيت سوق الحساب، ومخزن البيت كله.
      const { data: me } = await supabase.from("zad_users").select("country,cycle_start_day").eq("id", userId).maybeSingle();
      const { data: tzData } = await supabase.rpc("zad_market_timezone", { p_country: (me as { country?: string } | null)?.country ?? null });
      const tz = typeof tzData === "string" && tzData ? tzData : "UTC";
      const { data: fam } = await supabase.from("family_members").select("family_id").eq("user_id", userId).eq("is_home", true).maybeSingle();
      const familyId = (fam as { family_id?: string } | null)?.family_id ?? null;
      const { data: members } = familyId
        ? await supabase.from("family_members").select("user_id").eq("family_id", familyId)
        : { data: [] as Array<{ user_id: string }> };
      const homeUsers = [...new Set([userId, ...((members ?? []) as Array<{ user_id: string | null }>).map((m) => m.user_id).filter((x): x is string => !!x)])];
      const [{ data: pantry, error: pantryError }, { data: obs, error: obsError }] = await Promise.all([
        supabase.from("zad_inventory").select("item_name,quantity,unit,low_stock_threshold,category,restock_mode,restock_cycle_days,created_at")
          .or(familyId ? `user_id.eq.${userId},family_id.eq.${familyId}` : `user_id.eq.${userId}`).limit(300),
        supabase.from("zad_inventory_observations").select("item_name,observed_at")
          .in("user_id", homeUsers).in("source", [...PURCHASE_SOURCES])
          .gte("observed_at", new Date(Date.now() - STAPLE_WINDOW_DAYS * 86_400_000).toISOString())
          .order("observed_at", { ascending: false }).limit(2000),
      ]);
      const habitTxns = txns as Array<{ amount: number | null; merchant_name: string | null; category: string | null; created_at: string | null; is_expense: boolean | null }>;

      // Upsert profile — ملف الفلوس بس للي عنده معاملات: متوسط صرف صفر لحساب ماسجلش حاجة رقم مخترع.
      const { error: upsertError } = !txns.length ? { error: null } : await supabase.from("user_behavior_profile").upsert({
        favorite_stores: favoriteStores(habitTxns, tz),
        // ١٠.١ الشريحة ٤هـ: إيقاع البيت كله (شهري بالجملة بعد القبض / أسبوعي / كل كام يوم) جنب مواعيده.
        shopping_rhythm: (() => {
          const r = shoppingRhythm(habitTxns, tz);
          return { ...r, ...householdRhythm(habitTxns, tz, (me as { cycle_start_day?: number | null } | null)?.cycle_start_day, r.typical_gap_days) };
        })(),
        item_cycles: itemCycles(pantry ?? [], purchaseDaysByItem(obs ?? []), Date.now(), 40, await loadFactCycles(supabase, userId)),
        timezone: tz,
        user_id: userId,
        avg_weekly_spending: Math.round(avgWeeklySpending * 100) / 100,
        top_spending_categories: topCategories,
        spending_pattern_by_weekday: weekdayPattern,
        subscription_load_monthly: subMonthly,
        last_updated_at: new Date().toISOString(),
      });

      if (upsertError) {
        console.error(`[BehaviorProfile] Upsert failed for ${userId}: ${upsertError.message}`);
        errors.push({ user_id: userId, message: upsertError.message });
        continue;
      }
      // E33-1: السلع الأساسية للبيت (zad_household_twin). قراية فشلت = مانلمسش السمات: فاضي مش معناه «مفيش دليل».
      const staples = !pantryError && !obsError ? stapleTraits(obs ?? [], pantry ?? []) : null;
      if (staples) {
        const { error: twinError } = await supabase.rpc("zad_twin_write_staples", { p_user: userId, p_rows: staples });
        if (twinError) {
          console.error(`[BehaviorProfile] twin write failed for ${userId}: ${twinError.message}`);
          errors.push({ user_id: userId, message: twinError.message });
        }
      }
      // E33-2: باقي السمات (traits.ts). الاستهلاك محتاج كل القرايات، مش الشرا بس.
      const { data: readings, error: readingsError } = await supabase.from("zad_inventory_observations")
        .select("user_id,item_name,qty,observed_at,source").in("user_id", homeUsers)
        .gte("observed_at", new Date(Date.now() - CONSUMPTION_WINDOW_DAYS * 86_400_000).toISOString())
        .order("observed_at", { ascending: false }).limit(1000);
      const behaviour = behaviourTraits({
        txns: await twinHistory(userId),
        purchases: obsError ? null : obs ?? [],
        readings: readingsError ? null : (readings ?? []) as Reading[],
        pantry: pantryError ? null : pantry ?? [],
        staples,
        contexts: await contextHistory(userId),
      }, tz);
      if (behaviour.kinds.length) {
        const { error: traitsError } = await supabase.rpc("zad_twin_write_traits", {
          p_user: userId,
          p_traits: behaviour.kinds,
          p_rows: behaviour.rows,
        });
        if (traitsError) {
          console.error(`[BehaviorProfile] traits write failed for ${userId}: ${traitsError.message}`);
          errors.push({ user_id: userId, message: traitsError.message });
        }
      }
      successCount++;
    }

    return new Response(JSON.stringify({ users_found: userIds.length, processed: successCount, errors }), {
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    // See the note in amazon-creators-search: `unknown` catch binding, narrowed
    // with the same helper shape the CI-gated functions use.
    const msg = String((e as { message?: string })?.message ?? e);
    console.error(`[BehaviorProfile] Error: ${msg}`);
    return new Response(JSON.stringify({ error: msg }), { status: 500, headers: { "Content-Type": "application/json" } });
  }
});
