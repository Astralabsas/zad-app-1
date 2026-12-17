// 4.25 + 4.27: سطر هادي للعيلة (مين يعرف) وسطر الجمهور (بيوت زيك). خلف ZAD_AWARE، على كرون الساعة جنب awareWiring.
// بيعدّي من pushToDevice. «قيل» = صف في zad_attention_sends بقناة `aware:<key>` و critical=true (زي awareWiring). مابينفّذش حاجة.
// 4.25: ملاحظات رخيصة عن الطفل (موعد غير طبي في ٢٤ ساعة، رصيد أقل من الحد اليومي) بتروح للي whoTell يحدده. من غير بيانات صحة ولا عنوان موعد.
// 4.27: سعر المستخدم نفسه أعلى بوضوح من وسيط ٣ بيوت أو أكتر (crowdFloor + crowdPattern)؛ القراية من zad_crowd_price_index فالقاصر والصحة والمقفّلين برّه.
// المسؤول من zad_relative_care (مقبول)، ولو مفيش فالأهل. 4.26 (councilMerge) مش متوصّل: مفيش جدول اختيارات/أصوات لكل فرد في اجتماع العيلة (family_chores بس)؛ يتوصّل لما يتعمل جدول، من غير ما نخترع سكيما هنا.
// shortcut: ساعات الهدوء من zad_users.sleep_* بس، والرصيد المنخفض بيتكرر أسبوعياً.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Member, type Note, whoTell } from "../_shared/whoTell.ts";
import { crowdPattern, type Pattern } from "../_shared/crowdPattern.ts";
import { homeMap, medianOf, withoutOutliers } from "./crowdFloor.ts";
import { hourIn, isPrivateAppointmentKind, pickBackupMember } from "./awareWiring.ts";
export { pickBackupMember };
import { quietWindowOf } from "./shared.ts";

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

export type FamPush = (userId: string, title: string, body: string) => Promise<string>;

async function allowedNow(sb: SupabaseClient, uid: string, now: Date): Promise<boolean> {
  const { data: u } = await sb.from("zad_users").select("timezone,sleep_bed,sleep_wake").eq("id", uid).maybeSingle();
  const r = u as { timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
  const w = quietWindowOf(r?.sleep_bed, r?.sleep_wake), h = hourIn(r?.timezone || "Africa/Cairo", now);
  return w.start > w.end ? !(h >= w.start || h < w.end) : !(h >= w.start && h < w.end);
}

export async function runFamilyAware(sb: SupabaseClient, push: FamPush, now: Date = new Date()) {
  const today = now.toISOString().slice(0, 10), week = `${today.slice(0, 4)}w${Math.floor(now.getTime() / (7 * DAY))}`;
  let sent = 0, skipped = 0;
  const said = async (uid: string, prefix: string, hours: number) => {
    const { data } = await sb.from("zad_attention_sends").select("channel").eq("user_id", uid).like("channel", `${prefix}%`).gte("sent_at", new Date(now.getTime() - hours * 3_600_000).toISOString()).limit(1);
    return (data ?? []).length > 0;
  };
  const mark = (uid: string, key: string) => sb.from("zad_attention_sends").insert({ user_id: uid, channel: `aware:${key}`, critical: true });

  // ── 4.25 ──
  const { data: mrows } = await sb.from("family_members").select("id,family_id,user_id,role,alias,member_kind,birth_year,balance,daily_limit").not("family_id", "is", null);
  const fams = new Map<string, FamRow[]>();
  for (const m of (mrows ?? []) as FamRow[]) fams.set(m.family_id, [...(fams.get(m.family_id) ?? []), m]);
  for (const ms of fams.values()) {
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
    const { data: act } = await sb.rpc("zad_active_user_ids", { p_days: 7 });
    const ids = ((act ?? []) as Array<string | { zad_active_user_ids?: string }>).map((r) => typeof r === "string" ? r : String(r?.zad_active_user_ids ?? "")).filter(Boolean);
    const { data: oo } = await sb.from("zad_crowd_optouts").select("user_id").in("user_id", ids.length ? ids : ["00000000-0000-0000-0000-000000000000"]);
    const out = new Set(((oo ?? []) as { user_id: string }[]).map((r) => r.user_id));
    for (const uid of ids) {
      if (out.has(uid)) continue; // اللي قفل المشاركة مابياخدش من الجمهور كمان
      try {
        if (await said(uid, "aware:crowd:", 24 * 7) || await said(uid, "aware:", 20)) continue;
        const { data: mine } = await sb.from("zad_crowd_price_index").select("item_name,price,location").eq("user_id", uid).gte("timestamp", new Date(now.getTime() - 30 * DAY).toISOString()).limit(200);
        const own = ((mine ?? []) as Array<{ item_name: string; price: number; location: string | null }>).filter((r) => Number(r.price) > 0);
        const loc = own.find((r) => r.location)?.location;
        if (!own.length || !loc) continue;
        const names = [...new Set(own.map((r) => r.item_name))].slice(0, 20);
        const { data: oth } = await sb.from("zad_crowd_price_index").select("item_name,price,user_id").in("item_name", names).eq("location", loc).neq("user_id", uid).gte("timestamp", new Date(now.getTime() - 60 * DAY).toISOString()).limit(1000);
        const rows = withoutOutliers((oth ?? []) as Array<{ item_name: string; price: number; user_id: string | null }>).filter((r) => r.user_id);
        const homes = await homeMap(sb, rows.map((r) => r.user_id!));
        const pats = crowdPattern(rows.map((r) => ({ householdId: homes.get(r.user_id!) ?? r.user_id!, key: r.item_name.trim().toLowerCase(), value: Number(r.price) })), 3);
        const line = crowdLine(own, pats);
        if (!line || !(await allowedNow(sb, uid, now))) continue;
        if ((await push(uid, "زاد", line.text)) === "sent") { await mark(uid, line.key); sent++; } else skipped++;
      } catch (e) { console.error("[aware:crowd] user failed:", (e as Error).message); skipped++; }
    }
  } catch (e) { console.error("[aware:crowd] failed:", (e as Error).message); }
  return { sent, skipped };
}
