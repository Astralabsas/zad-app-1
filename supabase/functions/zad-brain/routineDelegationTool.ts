// 7.6: «كل جمعة ضيف العيش والبن للقايمة لوحدك». أداة الشات `delegate_routine` (create | list | stop) + المنفّذ الساعي.
// خلف ZAD_ROUTINE_DELEGATION (مقفول). الشريحة دي: تسوق يومي أو أسبوعي بس (rule_kind=recurring_staple، scope=shopping).
// الكتابة على القايمة بتعدّي من executeRoutineDelegation → zad_commit_intent فقط. القاعدة نفسها صف في zad_routine_delegations.
// السيرفر service_role: الـRLS مابتتطبّقش، وzad_revoke_routine_delegation بتسمح لـauth.uid() الفاضي، فالملكية بنتأكد منها هنا بـuser_id قبل الإلغاء.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import {
  executeRoutineDelegation,
  type RoutineRule,
  revokeRoutineRuleRpc,
  routineDelegationEnabled,
} from "../_shared/routineDelegation.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";
import { allPages } from "../_shared/allPages.ts";

export const WEEKDAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"] as const;
export type Weekday = typeof WEEKDAYS[number];
export const WEEKDAY_AR: Record<Weekday, string> = {
  sun: "الأحد", mon: "الإتنين", tue: "التلات", wed: "الأربع", thu: "الخميس", fri: "الجمعة", sat: "السبت",
};
export const MAX_ACTIVE_RULES = 5;
export const MAX_ITEMS_PER_RULE = 10;
export const DEFAULT_HOUR = 9;

const STOP_HINT = "لو عايزني أوقف قول: وقّف الروتين";

type RuleRow = {
  id: string; user_id: string; family_id: string | null; rule_kind: string; scope: string; title: string;
  schedule_cron: string | null; config: Record<string, unknown> | null; requires_confirm: boolean;
  enabled: boolean; revoked_at: string | null; created_at?: string | null;
};

export function toRule(r: RuleRow): RoutineRule {
  return {
    id: r.id, userId: r.user_id, familyId: r.family_id, ruleKind: r.rule_kind as RoutineRule["ruleKind"],
    scope: r.scope as RoutineRule["scope"], title: r.title, scheduleCron: r.schedule_cron,
    config: r.config ?? {}, requiresConfirm: r.requires_confirm, enabled: r.enabled, revokedAt: r.revoked_at,
  };
}

export function cleanItems(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const out: string[] = [];
  for (const v of raw) {
    const s = String(v ?? "").replace(/\s+/g, " ").trim().slice(0, 60);
    if (s.length >= 2 && !out.some((x) => x === s)) out.push(s);
  }
  return out;
}

export function joinAr(items: readonly string[]): string {
  if (items.length <= 1) return items[0] ?? "";
  return items.slice(0, -1).join("، ") + " و" + items[items.length - 1];
}

function describe(cfg: Record<string, unknown>): string {
  const items = cleanItems(cfg.items);
  const wd = String(cfg.weekday ?? "daily");
  const when = (WEEKDAYS as readonly string[]).includes(wd) ? `كل ${WEEKDAY_AR[wd as Weekday]}` : "كل يوم";
  return `${when} الساعة ${Number(cfg.hour ?? DEFAULT_HOUR)}: ${joinAr(items)}`;
}

export async function execDelegateRoutine(
  sb: SupabaseClient, userId: string, input: Record<string, unknown>, env?: (n: string) => string | undefined,
): Promise<string> {
  if (!routineDelegationEnabled(env)) return "مرفوض: تفويض الروتين مش متاح دلوقتي.";
  const action = String(input?.action ?? "");
  if (!["create", "list", "stop"].includes(action)) return "مرفوض: action لازم create أو list أو stop.";
  if (await isMinorAccount(sb, userId)) return "مرفوض: التفويض للبالغين بس.";

  const { data, error } = await sb.from("zad_routine_delegations")
    .select("id,user_id,family_id,rule_kind,scope,title,schedule_cron,config,requires_confirm,enabled,revoked_at")
    .eq("user_id", userId).eq("enabled", true).is("revoked_at", null).limit(50);
  if (error) return "ماتعملش: مقدرتش أقرا الروتينات دلوقتي. حاول تاني.";
  const active = (data ?? []) as RuleRow[];

  if (action === "list") {
    if (!active.length) return "مفيش روتين شغال دلوقتي.";
    return active.map((r, i) => `${i + 1}) ${describe(r.config ?? {})} [id=${r.id}]`).join("\n");
  }

  if (action === "stop") {
    const ref = String(input?.rule_id ?? "").trim();
    let target = ref ? active.find((r) => r.id === ref) : (active.length === 1 ? active[0] : undefined);
    if (!target && !ref && active.length > 1) return "عندك أكتر من روتين. اسأله يوقف انهي واحد (action=list تعرضهم).";
    if (!target) return "مفيش روتين شغال بالرقم ده.";
    const res = await revokeRoutineRuleRpc(sb as never, target.id);
    if (!res.ok) return `ماتوقفش: الروتين لسه شغال (${res.reason ?? "فشل"}). حاول تاني.`;
    return `اتوقف: ${describe(target.config ?? {})}. مش هيتكرر تاني.`;
  }

  // create
  const kind = String(input?.rule_kind ?? "recurring_staple");
  const scope = String(input?.scope ?? "shopping");
  if (kind !== "recurring_staple" || scope !== "shopping") {
    return "مرفوض: التفويض للتسوق المتكرر بس (زي العيش والبن). الفلوس والفواتير والصحة والدوا مش بتتفوّض.";
  }
  const items = cleanItems(input?.items);
  if (!items.length) return "مرفوض: محتاج اسم صنف واحد على الأقل.";
  if (items.length > MAX_ITEMS_PER_RULE) return `مرفوض: ${MAX_ITEMS_PER_RULE} أصناف بالكتير في الروتين الواحد.`;
  const wd = String(input?.weekday ?? "");
  const daily = wd === "daily";
  if (!daily && !(WEEKDAYS as readonly string[]).includes(wd)) return "مرفوض: weekday لازم يوم من الأسبوع أو daily.";
  const hour = input?.hour === undefined || input?.hour === null ? DEFAULT_HOUR : Number(input.hour);
  if (!Number.isInteger(hour) || hour < 0 || hour > 23) return "مرفوض: hour لازم رقم من ٠ لـ٢٣.";
  if (active.length >= MAX_ACTIVE_RULES) return `مرفوض: عندك ${MAX_ACTIVE_RULES} روتينات شغالة. وقّف واحد الأول.`;

  const config = { items, weekday: wd, hour, item_name: items[0] };
  const dow = daily ? "*" : String(WEEKDAYS.indexOf(wd as Weekday));
  const { error: insErr } = await sb.from("zad_routine_delegations").insert({
    user_id: userId, family_id: null, rule_kind: "recurring_staple", scope: "shopping",
    title: describe(config).slice(0, 160), schedule_cron: `0 ${hour} * * ${dow}`, config,
    requires_confirm: false, enabled: true,
  });
  if (insErr) return "ماتحفظش: مقدرتش أسجّل الروتين. حاول تاني.";
  return `اتسجّل: ${describe(config)}. ${STOP_HINT}.`;
}

// ───────────────────────── المنفّذ الساعي ─────────────────────────

export type RoutinePush = (userId: string, title: string, body: string) => Promise<string>;

export function localParts(now: Date, tz: string): { date: string; hour: number; weekday: Weekday } {
  let t = tz;
  try { new Intl.DateTimeFormat("en-US", { timeZone: t }); } catch { t = "Africa/Cairo"; }
  const date = new Intl.DateTimeFormat("en-CA", { timeZone: t, year: "numeric", month: "2-digit", day: "2-digit" }).format(now);
  const hour = Number(new Intl.DateTimeFormat("en-GB", { timeZone: t, hour: "2-digit", hour12: false }).format(now)) % 24;
  const wk = new Intl.DateTimeFormat("en-US", { timeZone: t, weekday: "short" }).format(now).toLowerCase().slice(0, 3);
  return { date, hour, weekday: (WEEKDAYS as readonly string[]).includes(wk) ? wk as Weekday : "sun" };
}

const norm = (s: string) => s.replace(/\s+/g, " ").trim().toLowerCase();

export async function runRoutineDelegations(sb: SupabaseClient, push: RoutinePush, now: Date = new Date(), env?: (n: string) => string | undefined, run: RunPart = {}) {
  const out = { rules: 0, ran: 0, added: 0, failed: 0, notified: 0 };
  if (!routineDelegationEnabled(env)) return out;
  const { data } = await allPages<RuleRow>((from, to) =>
    sb.from("zad_routine_delegations")
      .select("id,user_id,family_id,rule_kind,scope,title,schedule_cron,config,requires_confirm,enabled,revoked_at,created_at")
      .eq("enabled", true).is("revoked_at", null).eq("rule_kind", "recurring_staple").eq("scope", "shopping").order("id").range(from, to)
  );
  const all = data ?? [];
  const mine = new Set(accountsOfPart([...new Set(all.map((r) => r.user_id))], run.part, run.parts));
  const rules = all.filter((r) => mine.has(r.user_id));
  out.rules = rules.length;
  const tzCache = new Map<string, string>();
  const minorCache = new Map<string, boolean>();
  for (const r of rules) {
    try {
      const uid = r.user_id;
      if (!minorCache.has(uid)) minorCache.set(uid, await isMinorAccount(sb, uid));
      if (minorCache.get(uid)) continue;
      if (!tzCache.has(uid)) {
        const { data: u } = await sb.from("zad_users").select("country,timezone").eq("id", uid).maybeSingle();
        const row = u as { country?: string | null; timezone?: string | null } | null;
        let tz = row?.timezone || "";
        if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: row?.country ?? null })).data ?? "") || "Africa/Cairo";
        tzCache.set(uid, tz);
      }
      const tz = tzCache.get(uid)!;
      const cfg = r.config ?? {};
      const wd = String(cfg.weekday ?? "");
      const hour = Number(cfg.hour ?? DEFAULT_HOUR);
      const items = cleanItems(cfg.items).slice(0, MAX_ITEMS_PER_RULE);
      if (!items.length || !Number.isInteger(hour)) continue;
      const lp = localParts(now, tz);
      if (wd !== "daily" && wd !== lp.weekday) continue;
      if (lp.hour < hour) continue;
      // قاعدة اتعملت بعد ميعاد النهاردة ما تجرّيش بأثر رجعي: أول مرة من الميعاد الجاي.
      if (r.created_at) {
        const c = localParts(new Date(r.created_at), tz);
        if (c.date === lp.date && c.hour >= hour) continue;
      }

      // الأصناف المفتوحة في القايمة (بتاعت العميل أو عيلته): ماتتضافش مرتين.
      const { data: fm } = await sb.from("family_members").select("family_id").eq("user_id", uid).limit(10);
      const fams = ((fm ?? []) as { family_id: string | null }[]).map((x) => x.family_id).filter((x): x is string => !!x);
      const filter = [`user_id.eq.${uid}`, ...(fams.length ? [`family_id.in.(${fams.join(",")})`] : [])].join(",");
      const { data: open } = await sb.from("zad_shopping_list").select("item_name").or(filter).eq("is_purchased", false).limit(500);
      const openNames = new Set(((open ?? []) as { item_name: string }[]).map((x) => norm(x.item_name)));

      const added: string[] = [];
      let failed = false;
      for (let i = 0; i < items.length; i++) {
        if (openNames.has(norm(items[i]))) continue;
        // مفتاح ثابت لكل (قاعدة، صنف، يوم محلي): إعادة التشغيل أو الكراش في النص مايضيفوش مرتين.
        const res = await executeRoutineDelegation(sb as never, {
          rule: toRule({ ...r, config: { item_name: items[i], quantity: 1 } }),
          actor: { userId: uid, isMinor: false },
          windowKey: `${lp.date}-${i}`,
          flagEnabled: true,
        });
        if (res.committed) { if (!res.duplicate) added.push(items[i]); }
        else { failed = true; console.error(`[routine] ${r.id} item ${i}: ${res.rpcError ?? res.evaluation.reason}`); }
      }
      out.ran++;
      out.added += added.length;
      if (failed) out.failed++;
      else await sb.from("zad_routine_delegations").update({ last_run_at: now.toISOString() }).eq("id", r.id);

      if (added.length) {
        const channel = `routine:${r.id}:${lp.date}`;
        const { data: said } = await sb.from("zad_attention_sends").select("channel").eq("user_id", uid).eq("channel", channel).limit(1);
        if (!((said ?? []) as unknown[]).length) {
          // pushToDevice: ساعات الهدوء (قناة صامتة) وسقف الانتباه اليومي بيتطبقوا هناك.
          if ((await push(uid, "زاد", `ضفت ${joinAr(added)} للقايمة زي ما متفقين. ${STOP_HINT}`)) === "sent") {
            await sb.from("zad_attention_sends").insert({ user_id: uid, channel, critical: true });
            out.notified++;
          }
        }
      }
    } catch (e) { out.failed++; console.error("[routine] rule failed:", (e as Error).message); }
  }
  return out;
}
