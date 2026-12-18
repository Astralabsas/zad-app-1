// 4.26: مجلس العيلة (Family Council) — فتح جلسة قرار، تصويت الأعضاء (مع منع فيتو القاصر في المالي/الطبي)،
// وحسم القرار عبر councilMerge مع أوزان مقدمي الرعاية الافتراضية.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { councilMerge, type Verdict, type Wish } from "../_shared/councilMerge.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { recordAction } from "./audit.ts";
import type { AuditScope } from "./audit.ts";
import type { RunContext } from "./validators.ts";

export const PROTECTED_COUNCIL_DOMAINS = new Set([
  "financial",
  "finance",
  "money",
  "budget",
  "medical",
  "health",
  "medicine",
  "pharmacy",
]);

export interface CouncilMemberRow {
  id?: string | null;
  family_id?: string | null;
  user_id: string | null;
  role: string | null;
  alias: string | null;
  member_kind?: string | null;
  birth_year?: number | null;
}

export interface CouncilSessionRow {
  id: string;
  family_id: string;
  created_by: string;
  topic: string;
  domain: string;
  options: string[];
  status: string;
  verdict: Record<string, unknown> | null;
  created_at?: string;
  resolved_at?: string | null;
}

export interface CouncilVoteRow {
  id: string;
  session_id: string;
  family_id: string;
  voter_id: string;
  option: string;
  score: number;
  veto: boolean;
}

const CAREGIVER_ROLES = new Set(["admin", "head", "owner", "parent"]);

export function isProtectedCouncilDomain(domain: string | null | undefined): boolean {
  return PROTECTED_COUNCIL_DOMAINS.has(String(domain ?? "").trim().toLowerCase());
}

export function isMinorCouncilMember(
  member: Pick<CouncilMemberRow, "role" | "member_kind" | "birth_year"> | null | undefined,
  nowYear = new Date().getUTCFullYear(),
): boolean {
  if (!member) return false;
  const role = String(member.role ?? "").trim().toLowerCase();
  const kind = String(member.member_kind ?? "").trim().toLowerCase();
  if (role === "child" || kind === "child" || kind === "teen") return true;
  if (typeof member.birth_year === "number" && Number.isFinite(member.birth_year)) {
    return nowYear - member.birth_year < 18;
  }
  return false;
}

/**
 * أوزان افتراضية لمجلس العيلة:
 * - ولي الأمر/مقدّم الرعاية (admin/head/owner/parent): 2 في القرارات المالية/الطبية، و1.5 في القرارات العامة.
 * - الفرد البالغ: 1.
 * - القاصر (child/teen): 0.5 في القرارات المالية/الطبية (بدون فيتو)، و1 في القرارات العامة.
 */
export function defaultCouncilWeights(
  members: readonly CouncilMemberRow[],
  domain: string | null | undefined,
  nowYear = new Date().getUTCFullYear(),
): Record<string, number> {
  const protectedDomain = isProtectedCouncilDomain(domain);
  const weights: Record<string, number> = {};
  for (const m of members) {
    if (!m.user_id) continue;
    const role = String(m.role ?? "").trim().toLowerCase();
    const kind = String(m.member_kind ?? "").trim().toLowerCase();
    if (CAREGIVER_ROLES.has(role) || kind === "parent") {
      weights[m.user_id] = protectedDomain ? 2 : 1.5;
    } else if (isMinorCouncilMember(m, nowYear)) {
      weights[m.user_id] = protectedDomain ? 0.5 : 1;
    } else {
      weights[m.user_id] = 1;
    }
  }
  return weights;
}

export function normalizeCouncilOptions(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of raw) {
    const s = String(item ?? "").trim().slice(0, 80);
    if (!s || seen.has(s)) continue;
    seen.add(s);
    out.push(s);
  }
  return out;
}

function clampScore(raw: unknown, veto: boolean): number {
  if (raw === undefined || raw === null) return veto ? -1 : 1;
  const n = Number(raw);
  if (!Number.isFinite(n)) return veto ? -1 : 1;
  if (n < -1) return -1;
  if (n > 1) return 1;
  return Math.round(n * 1000) / 1000;
}

async function isVoterMinor(
  sb: SupabaseClient,
  voterId: string,
  member: CouncilMemberRow | undefined,
  nowYear: number,
): Promise<boolean> {
  if (isMinorCouncilMember(member, nowYear)) return true;
  return await isMinorAccount(sb, voterId, member?.role);
}

export async function execFamilyCouncil(
  sb: SupabaseClient,
  userId: string,
  input: any,
  ctx: RunContext,
  scope: AuditScope,
  now = new Date(),
): Promise<string> {
  const action = String(input?.action ?? "").trim();
  if (!["open", "vote", "resolve"].includes(action)) {
    return "مرفوض: action لازم يكون open أو vote أو resolve.";
  }

  const { data: meRaw, error: meErr } = await sb.from("family_members")
    .select("id,family_id,user_id,role,alias,member_kind,birth_year")
    .eq("user_id", userId)
    .eq("is_home", true)
    .maybeSingle();
  if (meErr) return `مرفوض: مقدرتش أقرا عضوية العيلة: ${meErr.message}`;
  const me = meRaw as CouncilMemberRow | null;
  if (!me?.family_id) {
    return "العميل مش في عيلة على زاد — مجلس العيلة للعيلات بس.";
  }
  const familyId = me.family_id;

  if (action === "open") {
    const topic = String(input?.topic ?? "").trim();
    if (topic.length < 2 || topic.length > 200) {
      return "مرفوض: موضوع مجلس العيلة لازم يكون من ٢ لـ٢٠٠ حرف.";
    }
    const domain = String(input?.domain ?? "general").trim().toLowerCase() || "general";
    if (domain.length > 40) return "مرفوض: domain طويل أوي.";
    const options = normalizeCouncilOptions(input?.options);
    if (options.length < 2 || options.length > 6) {
      return "مرفوض: مجلس العيلة محتاج من ٢ لـ٦ اختيارات مختلفة.";
    }

    const { data: created, error } = await sb.from("zad_family_council_sessions")
      .insert({
        family_id: familyId,
        created_by: userId,
        topic,
        domain,
        options,
        status: "open",
      })
      .select("id,family_id,created_by,topic,domain,options,status,created_at")
      .single();
    if (error || !created) {
      return `مرفوض: مقدرتش أفتح جلسة مجلس العيلة: ${error?.message ?? "unknown"}`;
    }
    const row = created as CouncilSessionRow;
    ctx.mutationCount++;
    ctx.mutations.push({ tool: "family_council", old: null, new: { action: "open", session_id: row.id, topic, domain } });
    await recordAction(sb, userId, scope, {
      tool: "family_council",
      input,
      table: "zad_family_council_sessions",
      targetId: row.id,
      previous: null,
      next: row,
    });
    return JSON.stringify({
      ok: true,
      action: "open",
      session_id: row.id,
      family_id: familyId,
      topic: row.topic,
      domain: row.domain,
      options: row.options,
      status: row.status,
    });
  }

  const sessionId = String(input?.session_id ?? "").trim();
  if (!sessionId) return "مرفوض: session_id مطلوب.";

  const { data: sessRaw, error: sessErr } = await sb.from("zad_family_council_sessions")
    .select("id,family_id,created_by,topic,domain,options,status,verdict,resolved_at")
    .eq("id", sessionId)
    .eq("family_id", familyId)
    .maybeSingle();
  if (sessErr) return `مرفوض: مقدرتش أقرا جلسة المجلس: ${sessErr.message}`;
  const session = sessRaw as CouncilSessionRow | null;
  if (!session) return "مرفوض: جلسة مجلس العيلة مش موجودة أو مش تبع عيلتك.";

  if (action === "vote") {
    if (session.status !== "open") {
      return "مرفوض: جلسة مجلس العيلة دي اتقفلت بالفعل.";
    }
    const option = String(input?.option ?? "").trim();
    const sessionOptions = normalizeCouncilOptions(session.options);
    if (!option || !sessionOptions.includes(option)) {
      return `مرفوض: الاختيار "${option}" مش من اختيارات الجلسة (${sessionOptions.join(" / ")}).`;
    }

    const veto = input?.veto === true;
    const score = clampScore(input?.score, veto);
    const minor = await isVoterMinor(sb, userId, me, now.getUTCFullYear());
    if (veto && isProtectedCouncilDomain(session.domain) && minor) {
      return "مرفوض: حساب القاصر لا يملك حق الفيتو في القرارات المالية أو الطبية — صوّت بالدرجة بس.";
    }

    const { data: voteRow, error: voteErr } = await sb.from("zad_family_council_votes")
      .upsert({
        session_id: session.id,
        family_id: familyId,
        voter_id: userId,
        option,
        score,
        veto,
      }, { onConflict: "session_id,voter_id,option" })
      .select("id,session_id,family_id,voter_id,option,score,veto,created_at")
      .single();
    if (voteErr) {
      return `مرفوض: مقدرتش أسجل التصويت: ${voteErr.message}`;
    }

    ctx.mutationCount++;
    ctx.mutations.push({ tool: "family_council", old: null, new: { action: "vote", session_id: session.id, option, score, veto } });
    await recordAction(sb, userId, scope, {
      tool: "family_council",
      input,
      table: "zad_family_council_votes",
      targetId: (voteRow as { id?: string } | null)?.id ?? null,
      previous: null,
      next: voteRow,
    });
    return JSON.stringify({
      ok: true,
      action: "vote",
      session_id: session.id,
      voter_id: userId,
      option,
      score,
      veto,
    });
  }

  // action === "resolve"
  if (session.status === "resolved" && session.verdict) {
    return JSON.stringify({
      ok: true,
      action: "resolve",
      already_resolved: true,
      session_id: session.id,
      topic: session.topic,
      domain: session.domain,
      verdict: session.verdict,
    });
  }

  const protectedDomain = isProtectedCouncilDomain(session.domain);
  const resolverMinor = await isVoterMinor(sb, userId, me, now.getUTCFullYear());
  if (protectedDomain && resolverMinor) {
    return "مرفوض: حساب القاصر لا يقدر يحسم قرار مالي أو طبي في مجلس العيلة.";
  }

  const [{ data: memberRows, error: mErr }, { data: voteRows, error: vErr }] = await Promise.all([
    sb.from("family_members")
      .select("id,family_id,user_id,role,alias,member_kind,birth_year")
      .eq("family_id", familyId),
    sb.from("zad_family_council_votes")
      .select("id,session_id,family_id,voter_id,option,score,veto")
      .eq("session_id", session.id),
  ]);
  if (mErr) return `مرفوض: مقدرتش أقرا أعضاء العيلة: ${mErr.message}`;
  if (vErr) return `مرفوض: مقدرتش أقرا أصوات المجلس: ${vErr.message}`;

  const members = (memberRows ?? []) as CouncilMemberRow[];
  const votes = (voteRows ?? []) as CouncilVoteRow[];
  const options = normalizeCouncilOptions(session.options);
  const weights = defaultCouncilWeights(members, session.domain, now.getUTCFullYear());

  if (input?.weights && typeof input.weights === "object" && !Array.isArray(input.weights)) {
    for (const [k, val] of Object.entries(input.weights as Record<string, unknown>)) {
      const w = Number(val);
      if (Number.isFinite(w) && w >= 0 && w <= 10) {
        weights[k] = w;
      }
    }
  }

  const memberByUid = new Map(members.filter((m) => m.user_id).map((m) => [m.user_id as string, m]));
  const minorVoterCache = new Map<string, boolean>();
  const wishes: Wish[] = [];
  for (const v of votes) {
    let minor = minorVoterCache.get(v.voter_id);
    if (minor === undefined) {
      minor = await isVoterMinor(sb, v.voter_id, memberByUid.get(v.voter_id), now.getUTCFullYear());
      minorVoterCache.set(v.voter_id, minor);
    }
    wishes.push({
      memberId: v.voter_id,
      option: v.option,
      score: Number(v.score),
      // Defense in depth: minors can never veto financial/medical sessions.
      veto: Boolean(v.veto) && !(protectedDomain && minor),
    });
  }

  const verdict: Verdict = councilMerge(options, wishes, weights);
  const resolvedAt = now.toISOString();
  const verdictPayload = {
    option: verdict?.option ?? null,
    total: verdict?.total ?? null,
    unhappy: verdict?.unhappy ?? [],
    weights,
    votes_count: wishes.length,
    domain: session.domain,
  };

  const { error: updErr } = await sb.from("zad_family_council_sessions")
    .update({
      status: "resolved",
      verdict: verdictPayload,
      resolved_at: resolvedAt,
    })
    .eq("id", session.id)
    .eq("family_id", familyId);
  if (updErr) {
    return `مرفوض: مقدرتش أحفظ قرار المجلس: ${updErr.message}`;
  }

  ctx.mutationCount++;
  ctx.mutations.push({
    tool: "family_council",
    old: { status: session.status },
    new: { status: "resolved", verdict: verdictPayload },
  });
  await recordAction(sb, userId, scope, {
    tool: "family_council",
    input,
    table: "zad_family_council_sessions",
    targetId: session.id,
    previous: { status: session.status, verdict: session.verdict },
    next: { status: "resolved", verdict: verdictPayload, resolved_at: resolvedAt },
  });

  return JSON.stringify({
    ok: true,
    action: "resolve",
    session_id: session.id,
    topic: session.topic,
    domain: session.domain,
    verdict,
    weights,
    votes_count: wishes.length,
    resolved_at: resolvedAt,
  });
}
