// execCoParent.ts — 8.5: message_coparent { child, domain, text, at? }. أب وأم منفصلين في بيتين: رسالة للوالد التاني عن طفلهم المشترك بس
// (جدول، دوا، مدرسة، توصيلة). بتتسجّل في zad_agent_handoffs (coparent_sync) ولا بتتبعت وقتها؛ deliverDueHandoffs هو اللي يوصّلها.
// السيرفر هو اللي يلاقي الطفل والوالد التاني من هوية المنادي (ربط حضانة فعّال + جدول معتمد)؛ الموديل مابيدّيش id ولا عيلة.
// ورا ZAD_FAMILY_MESH. الـI/O ورا CoParentPort عشان التست يشتغل من غير قاعدة بيانات.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentHandoffRecord, buildMemberAgentHandoff, CROSS_HOME_ALLOWED_DOMAINS, familyMeshEnabled, type HandoffDomain, isMinorMeshMember, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { RELAY_TEXT_MAX } from "./execFamilyRelay.ts";
import { handoffDeliverAt, plainAr } from "./execMemberHandoff.ts";
import { isExplicitApproval } from "./memberGoalWiring.ts";

export interface CoParentKid { personId: string; name: string; parents: MeshMember[] }

export interface CoParentPort {
  insert(row: AgentHandoffRecord): Promise<string | null>;
  /** أطفال المنادي اللي ليهم ربط حضانة فعّال وجدول معتمد، وكل طفل معاه الوالدين البالغين في البيت التاني. null = مش في عيلة. */
  coparentHome(userId: string): Promise<{ sender: MeshMember; kids: CoParentKid[] } | null>;
  /** zad_handoff_are_coparents: نفس شرط الداتابيز قبل ما نكتب. */
  areCoparents(familyId: string, from: string, to: string, personId: string): Promise<boolean>;
}

const MAX_AHEAD_MS = 30 * 86_400_000;

// فلوس ونفقة (بعد التطبيع: ة→ه، ى→ي، من غير تشكيل).
const MONEY = /فلوس|نفقه|مصاريف|مصروف|مؤخر|ميراث|راتب|مرتب|ادفع|دفع|سدد|(^|\s)حول(ي|ت|لي)(\s|$)|تحويل|قسط|فاتور|اشتر|(^|\s)(دين|ديون)(\s|$)|سلف|بنك|حساب(ي|ك|ه|ها)(\s|$)|جنيه|دولار|ريال|درهم|مبلغ|تكلف|ثمن|سعر|\d\s*(ج|جنيه|\$)/;
// حياة خاصة: شريك جديد، علاقات، قضايا، أو سؤال عن تحركات الوالد التاني.
const PRIVATE = /جوزك|مراتك|زوجك|زوجتك|خطيب|صاحبتك|صاحبك|علاقه|علاقات|حبيب|شريك|طلاق|طلقن|محام|محكمه|قضيه|قضايا|دعوي|حضانه|شغلك|عنوانك|بتروح فين|رايح فين|رايحه فين|بتسهر|سهر|مين اللي|حياتك|حياه خاصه|سلوكك|اخلاقك|ديانتك|فضيح/;
const ALARM = /منبه|^صحي(\s|$)|(^|\s)صحي(ني|نا|ه|ها|هم)(\s|$)/;

/** أول سبب رفض للنص نفسه (مش بس الـdomain المعلن)، أو null. */
export function coparentTextProblem(text: string): string | null {
  const t = plainAr(text);
  if (ALARM.test(t)) return "مرفوض: مينفعش تظبط منبّه على موبايل بيت تاني.";
  if (MONEY.test(t)) return "مرفوض: الفلوس والنفقة مش بتتبعت من هنا. الرسالة بين البيتين عن الطفل بس.";
  if (PRIVATE.test(t)) return "مرفوض: الرسالة دي مش عن الطفل. هنا جدوله ودواه ومدرسته وتوصيلته بس.";
  return null;
}

export async function execMessageCoparent(
  userId: string, input: any, port: CoParentPort, said: string | undefined, nowMs = Date.now(),
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: التنسيق مع الوالد التاني مش متاح دلوقتي.";
  const childHint = typeof input?.child === "string" ? input.child.trim() : "";
  const text = typeof input?.text === "string" ? input.text.trim() : "";
  const domain = typeof input?.domain === "string" ? input.domain.trim().toLowerCase() : "";
  if (!text) return "مرفوض: نص الرسالة لازم يتحدد.";
  if (text.length > RELAY_TEXT_MAX) return `مرفوض: الرسالة أطول من ${RELAY_TEXT_MAX} حرف.`;
  if (!CROSS_HOME_ALLOWED_DOMAINS.has(domain)) {
    return "مرفوض: الرسالة للوالد التاني عن جدول الطفل أو دواه أو مدرسته أو توصيلته بس.";
  }
  const problem = coparentTextProblem(text);
  if (problem) return problem;
  let atMs: number | null = null;
  if (input?.at !== undefined && input?.at !== null && input?.at !== "") {
    atMs = Date.parse(String(input.at));
    if (!Number.isFinite(atMs) || atMs < nowMs - 300_000 || atMs > nowMs + MAX_AHEAD_MS) {
      return "مرفوض: الميعاد لازم يبقى جاي خلال ٣٠ يوم بصيغة ISO مع الـoffset.";
    }
  }

  const home = await port.coparentHome(userId);
  if (!home) return "مرفوض: الأداة دي للعيلات بس.";
  if (isMinorMeshMember(home.sender)) return "مرفوض: حساب القاصر لا يقدر يبعت تنسيق للوالد التاني.";
  if (home.kids.length === 0) return "مرفوض: مفيش ربط حضانة فعّال وجدول معتمد لطفل ليك، فمفيش رسالة للوالد التاني.";

  // الطفل بالاسم اللي العميل بيستعمله؛ من غير اسم يتحدد لو طفل واحد بس، غير كده بنسأل ومابنخمّنش.
  const want = plainAr(childHint).trim();
  const kids = want ? home.kids.filter((k) => plainAr(k.name).trim() === want) : home.kids;
  if (kids.length === 0) return `no_child: مفيش طفل بالاسم ده في الحضانة المشتركة. اسأل العميل يقصد مين: ${home.kids.map((k) => k.name).join(" ولا ")}.`;
  if (kids.length > 1) return `ambiguous: ${kids.map((k) => k.name).join(" ولا ")}؟ اسأل العميل يقصد مين ومتخمّنش.`;
  const kid = kids[0];

  // الوالد التاني: بالغ مسؤول في البيت التاني ومعاه نفس الربط. أكتر من واحد أو مفيش = مانبعتش.
  const parents: MeshMember[] = [];
  for (const m of kid.parents) {
    if (!isMinorMeshMember(m) && await port.areCoparents(home.sender.familyId, userId, m.userId, kid.personId)) parents.push(m);
  }
  if (parents.length === 0) return `مرفوض: مفيش والد تاني مربوط بـ${kid.name}.`;
  if (parents.length > 1) return `مرفوض: مش قادر أحدد المستلم بأمان لـ${kid.name}، فمفيش حاجة اتبعتت.`;
  const target = { ...parents[0], alias: "coparent" };

  const built = buildMemberAgentHandoff({
    sender: home.sender, members: [home.sender, target], targetHint: "coparent", message: text,
    handoffKind: "reminder", domain: domain as HandoffDomain, subjectPersonId: kid.personId,
    crossHomeChildOnly: true, hasActiveCustodyLink: true,
    ...(atMs !== null ? { scheduledAtIso: new Date(atMs).toISOString() } : {}),
    enableCalmMediation: input?.as_is !== true,
    extraPayload: { deliver_at: new Date(handoffDeliverAt(atMs, nowMs)).toISOString(), child_name: kid.name },
  });
  if (!built.ok) return built.messageAr;
  if (built.mediation) {
    return `calmer: ماتسجّلتش لسه. الكلام ممكن يجرح. اعرض على العميل الصيغة دي: «${built.mediation.suggestedText}» واسأله: ` +
      "يبعتها، ولا كلامه زي ما هو (وقتها نادي الأداة بـas_is=true بعد موافقته)، ولا يلغي. ماتختارش عنه.";
  }
  // العميل يشوف النص بالظبط ويوافق عليه في رسالته الحالية قبل أي كتابة.
  if (!isExplicitApproval(said)) {
    return `approval: ماتسجّلتش. اعرض على العميل النص ده بالظبط: «${text}» (عن ${kid.name}${atMs !== null ? `، الميعاد ${String(input.at).slice(0, 16).replace("T", " ")}` : ""}) ` +
      "واسأله يوافق على إرساله للوالد التاني. بعد ما يرد بموافقة صريحة في رسالته الجاية نادي الأداة تاني بنفس النص.";
  }
  const err = await port.insert(built.handoff);
  if (err) return `مقدرتش أسجّل الرسالة: ${err}`;
  return `scheduled: الرسالة عن ${kid.name} اتسجّلت للوالد التاني — **لسه ماوصلتش**، هتوصله لوحدها على زاد بتاعه في حدود ساعات هدوءه. ماتقولش إنها وصلت.`;
}

export function supabaseCoParentPort(sb: SupabaseClient): CoParentPort {
  const caregiver = ["admin", "head", "owner", "parent"];
  const kind = (k?: string | null) => (k === "parent" || k === "child" || k === "elder" ? k : null);
  return {
    async insert(row) {
      const { error } = await sb.from("zad_agent_handoffs").insert(row);
      return error ? error.message : null;
    },
    async areCoparents(familyId, from, to, personId) {
      const { data } = await sb.rpc("zad_handoff_are_coparents", { p_family_id: familyId, p_from_user_id: from, p_to_user_id: to, p_subject_person_id: personId });
      return data === true;
    },
    async coparentHome(userId) {
      const { data: me } = await sb.from("family_members").select("family_id,role,member_kind,birth_year,child_mode,alias")
        .eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      const m = me as { family_id?: string; role?: string | null; member_kind?: string | null; birth_year?: number | null; child_mode?: boolean | null; alias?: string | null } | null;
      if (!m?.family_id) return null;
      const fam = m.family_id;
      const sender: MeshMember = { userId, memberId: "", alias: m.alias ?? null, role: m.role ?? null, chatId: null, familyId: fam, memberKind: kind(m.member_kind), birthYear: m.birth_year ?? null, childMode: m.child_mode ?? null };
      const { data: cc } = await sb.from("zad_custody_children").select("id,link_id,family_a,family_b,a_member_id,a_name,b_member_id,b_name")
        .or(`family_a.eq.${fam},family_b.eq.${fam}`);
      const children = (cc ?? []) as Array<{ id: string; link_id: string; family_a: string; family_b: string; a_member_id: string | null; a_name: string | null; b_member_id: string | null; b_name: string | null }>;
      if (children.length === 0) return { sender, kids: [] };
      // ربط فعّال وجدول معتمد بس (غير كده مفيش تنسيق).
      const [{ data: links }, { data: sch }] = await Promise.all([
        sb.from("zad_family_links").select("id").eq("status", "active").in("id", children.map((c) => c.link_id)),
        sb.from("zad_custody_schedules").select("child_id").eq("status", "active").in("child_id", children.map((c) => c.id)),
      ]);
      const liveLinks = new Set(((links ?? []) as Array<{ id: string }>).map((l) => l.id));
      const liveKids = new Set(((sch ?? []) as Array<{ child_id: string }>).map((s) => s.child_id));
      const { data: ps } = await sb.from("zad_persons").select("id,display_name,linked_user_id,name_key,kind").eq("household_id", fam).is("archived_at", null);
      const persons = (ps ?? []) as Array<{ id: string; display_name: string; linked_user_id: string | null; name_key: string | null; kind: string }>;
      const out: CoParentKid[] = [];
      for (const c of children.filter((x) => liveLinks.has(x.link_id) && liveKids.has(x.id))) {
        const mine = c.family_a === fam;
        const memberId = mine ? c.a_member_id : c.b_member_id;
        const name = mine ? c.a_name : c.b_name;
        const otherFam = mine ? c.family_b : c.family_a;
        let person: { id: string; display_name: string } | undefined;
        if (memberId) {
          const { data: fm } = await sb.from("family_members").select("person_id,user_id").eq("id", memberId).maybeSingle();
          const r = fm as { person_id?: string | null; user_id?: string | null } | null;
          person = persons.find((p) => p.id === r?.person_id || (r?.user_id != null && p.linked_user_id === r.user_id));
        } else if (name) {
          const { data: key } = await sb.rpc("zad_person_key", { p_text: name });
          person = persons.find((p) => p.kind === "child" && p.linked_user_id === null && key != null && p.name_key === key);
        }
        if (!person) continue;
        const { data: ad } = await sb.from("family_members").select("user_id,member_id:id,role,member_kind,birth_year,child_mode,alias")
          .eq("family_id", otherFam).in("role", caregiver).not("user_id", "is", null);
        const parents = ((ad ?? []) as Array<{ user_id: string; member_id: string; role: string | null; member_kind: string | null; birth_year: number | null; child_mode?: boolean | null; alias: string | null }>)
          .filter((a) => a.member_kind !== "child" && a.member_kind !== "teen")
          .map((a): MeshMember => ({ userId: a.user_id, memberId: a.member_id, alias: a.alias, role: a.role, chatId: null, familyId: otherFam, memberKind: kind(a.member_kind), birthYear: a.birth_year, childMode: a.child_mode ?? null }));
        out.push({ personId: person.id, name: person.display_name, parents });
      }
      return { sender, kids: out };
    },
  };
}
