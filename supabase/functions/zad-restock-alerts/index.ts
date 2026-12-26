// zad-restock-alerts — م٦.٢: كرون يومي بيبعت تنبيه «محتاجه وقريب» في مركز الإشعارات.
// الحارس: هيدر X-Restock-Alert-Cron-Secret (verify_jwt = false زي zad-fx-refresh). القرار في _shared/or/restockAlertDispatch.ts.
// مابيكتبش في جداول الباب: app_notifications وسجل التنبيهات بس، زي restock_link.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { secretMatches } from "../_shared/cronSecret.ts";
import { alertPartnersOfShortage, supabasePartnerAlertPort } from "../_shared/or/partnerPantryAlert.ts";
import { type Candidate, essentialNames, planRestockAlert } from "../_shared/or/restockAlertDispatch.ts";
import type { AlertHold } from "../zad-brain/shared.ts";
import { wordFor } from "../_shared/notifyWording.ts";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

Deno.serve(async (req) => {
  if (!(await secretMatches(req.headers.get("X-Restock-Alert-Cron-Secret"), "ZAD_RESTOCK_ALERT_CRON_SECRET"))) {
    return json({ error: "unauthorized" }, 401);
  }
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await sb.rpc("zad_restock_alert_candidates", { p_limit: 500 });
  if (error) {
    console.error("[restock-alerts] candidates:", error.message);
    return json({ error: "candidates_failed" }, 500);
  }
  const rows = (data ?? []) as Candidate[];
  const { data: holds } = await sb.from("zad_users").select("id,alert_hold_from,alert_hold_to,alert_hold_until")
    .in("id", rows.map((c) => c.user_id)).not("alert_hold_until", "is", null);
  const holdOf = new Map(((holds ?? []) as Array<{ id: string } & AlertHold>).map((h) => [h.id, h]));
  // الضروري بيتقدّم تحت السقف اليومي. القراية لو فشلت الترتيب بيفضل زي الأول.
  const ids = rows.map((c) => c.user_id);
  const [profiles, staples] = await Promise.all([
    sb.from("user_behavior_profile").select("user_id,item_cycles").in("user_id", ids),
    sb.from("zad_inventory").select("user_id,item_name").in("user_id", ids).eq("restock_mode", "staple"),
  ]);
  if (profiles.error || staples.error) console.error("[restock-alerts] essentials:", (profiles.error ?? staples.error)!.message);
  const essentialOf = essentialNames(profiles.data ?? [], staples.data ?? []);
  const stats: Record<string, number> = { sent: 0 };
  const now = Date.now();
  const partnerPort = supabasePartnerAlertPort(sb);
  for (const c of rows) {
    c.hold = holdOf.get(c.user_id) ?? null;
    c.essential = essentialOf.get(c.user_id) ?? [];
    try {
      const plan = await planRestockAlert(sb, c, now);
      if (!plan.send) {
        stats[plan.reason] = (stats[plan.reason] ?? 0) + 1;
        continue;
      }
      const note = await sb.from("app_notifications").insert({ user_id: c.user_id, ...await wordFor(sb, c.user_id, plan.title, plan.body, []), bot_push: true });
      if (note.error) throw new Error(note.error.message);
      const log = await sb.from("zad_restock_alert_log").insert(plan.itemKeys.map((item_key) => ({ user_id: c.user_id, item_key })));
      if (log.error) console.error("[restock-alerts] log:", log.error.message);
      stats.sent++;
      // E24.2: تنبيه الشريك بعد نجاح تنبيه صاحب المخزون. فشله مايأثرش على تنبيه صاحبه (alertPartnersOfShortage مابيرميش).
      for (const [k, v] of Object.entries(await alertPartnersOfShortage(partnerPort, c.user_id, plan.itemKeys, now))) {
        stats[k] = (stats[k] ?? 0) + v;
      }
    } catch (e) {
      stats.failed = (stats.failed ?? 0) + 1;
      console.error("[restock-alerts] household failed:", (e as Error).message);
    }
  }
  console.log("[restock-alerts]", JSON.stringify(stats));
  return json({ ok: true, ...stats });
});
