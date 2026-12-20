// 4.26 + 9.1: مجلس العيلة في العقل. القاعدة كلها (النصاب، الأوزان، الفيتو، الخصوصية) في zad_council_* على السيرفر،
// وهي نفسها اللي الشاشة بتناديها؛ هنا ترجمة الطلب والرد بس.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { amountsIn, needsTwoOk, twoOkAboveForUser, twoOkNote } from "../_shared/houseRules.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { type AuditScope, recordAction } from "./audit.ts";
import type { RunContext } from "./validators.ts";

export const COUNCIL_ACTIONS = ["list", "open", "vote", "resolve", "rate"] as const;

const REASONS: Record<string, string> = {
  not_in_family: "العميل مش في عيلة على زاد، ومجلس العيلة للعيلات بس.",
  bad_topic: "موضوع المجلس لازم يكون من ٢ لـ٢٠٠ حرف.",
  bad_domain: "نوع القرار مش مظبوط.",
  bad_options: "المجلس محتاج من ٢ لـ٦ اختيارات مختلفة وقصيرة.",
  minor_not_allowed: "قرارات الفلوس والصحة بيفتحها الكبار.",
  too_many_open: "فيه ٥ قرارات مفتوحة. اقفلوا واحد الأول.",
  not_found: "الجلسة دي مش موجودة في عيلتك.",
  closed: "الجلسة دي اتقفلت.",
  bad_option: "الاختيار ده مش من اختيارات الجلسة.",
  bad_score: "الدرجة لازم تكون من -١ لـ١.",
  minor_veto: "القاصر يقول رأيه، بس مالوش فيتو في الفلوس والصحة.",
  not_allowed: "الحسم والتقييم مش متاحين للحساب ده.",
  no_agreement: "مفيش اختيار عليه موافقة كفاية. محتاجين اختيار جديد.",
  tie: "تعادل. محتاجين تتكلموا أو حد يغيّر رأيه.",
};

export async function execFamilyCouncil(
  sb: SupabaseClient,
  userId: string,
  input: any,
  ctx: RunContext,
  scope: AuditScope,
): Promise<string> {
  const action = String(input?.action ?? "");
  const session = String(input?.session_id ?? "").trim();
  const [fn, args] = ({
    list: ["zad_council_state_as", {}],
    open: ["zad_council_open_as", {
      p_topic: input?.topic,
      p_domain: input?.domain ?? "general",
      p_options: input?.options,
      p_hours: Number(input?.closes_in_hours) || 48,
    }],
    vote: ["zad_council_vote_as", {
      p_session: session,
      p_option: input?.option,
      p_score: input?.score ?? null,
      p_veto: input?.veto === true,
    }],
    resolve: ["zad_council_resolve_as", { p_session: session }],
    rate: ["zad_council_outcome_as", { p_session: session, p_worked: input?.worked }],
  } as Record<string, [string, Record<string, unknown>]>)[action] ?? [];
  if (!fn) return "مرفوض: action لازم يكون list أو open أو vote أو resolve أو rate.";

  const { data, error } = await sb.rpc(fn, { p_uid: userId, ...args });
  if (error || !data) {
    console.error("family_council", action, error?.message);
    return "مرفوض: مجلس العيلة ماردّش دلوقتي، ومفيش حاجة اتسجلت.";
  }
  if (action === "list") return JSON.stringify({ ok: true, sessions: data.sessions });
  if (data.ok !== true) {
    if (data.reason === "need_votes") {
      return `مرفوض: لسه بدري على الحسم. قال رأيه ${data.have} والمطلوب ${data.need}.`;
    }
    return `مرفوض: ${REASONS[data.reason] ?? "الطلب ماتنفذش."}`;
  }
  if (data.already === true) return JSON.stringify({ action, ...data });

  ctx.mutationCount++;
  ctx.mutations.push({ tool: "family_council", old: null, new: { action, ...data } });
  // من غير target_table: صوت أو قرار عيلة مايترجعش بزرار «تراجع» بتاع فرد واحد.
  await recordAction(sb, userId, scope, { tool: "family_council", input, next: data });
  // 9.2: المجلس (في الـSQL) مابيطبّقش حد الصرف، فلو القرار فيه مبلغ من حد البيت وطالع بنقول إنه محتاج موافقة اتنين.
  const said = action === "open" ? [input?.topic, ...(Array.isArray(input?.options) ? input.options : [])] : action === "resolve" ? [data.topic, data.option] : [];
  const amounts = amountsIn(said.map(String).join(" "));
  const line = amounts.length ? await twoOkAboveForUser(sb, userId) : null;
  const over = line !== null && amounts.some((a) => needsTwoOk(line, a));
  // رقم الحد للكبار بس، زي الـsnapshot: القاصر ياخد إن ده محتاج موافقة اتنين من غير الرقم.
  const note = over ? { needs_two_approvals: true, ...(await isMinorAccount(sb, userId) ? {} : { note: twoOkNote(line!) }) } : {};
  return JSON.stringify({ action, ...data, ...note });
}
