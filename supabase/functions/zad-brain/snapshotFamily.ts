// م٤.٥ تمريرة ٣ج: جولة العيلة من buildSnapshot (نقل صافي، بدون تغيير سلوك). الكود بالحرف من index.ts؛
// الداتا بتتمرر كـparams: العضوية (famRes)، ومصفوفة dataErrors بتتعدّل بالـpush زي ما كانت، وSOURCE_LABELS.

import { choreLoad, type LoadChore } from "../_shared/choreLoad.ts";
import { loadFamilyScope, sharedFacts } from "../_shared/familyScope.ts";
import { type PollMember, type PollRow, type PollSummary, pollSummaries } from "./familyPolls.ts";
import { familyChat, kidsPlaces } from "./snapshotFields.ts";
import { pendingAlarmAsks, pendingRequests } from "./execMemberHandoff.ts";
import { pendingAgentAsks } from "./execAgentAsk.ts";
import { sharedFactLines } from "../_shared/sharedFactLines.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { familyHintLines } from "./memoryFixWire.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

/** صف ذاكرة زي ما zad_memory_live_notes / zad_memory_recall_entities بيرجّعوه. */
export type MemoryRow = {
  id: string; scope: string; note: string; confidence: number; evidence_count: number;
  last_seen: string | null; valid_until?: string | null; about?: string[] | null;
  /** ١٠.٢(ج): ملاحظة شاركها فرد تاني في العيلة — اسمه، و«العميل» فيها = هو. */
  shared_by?: string;
  /** م٩.٢ (20261122150000): العادة متوقفة لحد، والفرد اللي الحقيقة عنه. */
  paused_until?: string | null; member?: string | null;
};

export interface HouseholdMemberSnapshot {
  id: string;
  name: string;
  kind: string;
  relation: string | null;
  birth_year: number | null;
  linked_user_id: string | null;
  person_id: string | null;
  family_member_id?: string | null;
}

export interface PersonRelationSnapshot {
  person_id?: string;
  user_id?: string;
  member_id?: string;
  name: string;
  relation: string;
  label: string | null;
  source: string;
  kind?: string;
  birth_year?: number | null;
}

export interface SharedFamilyMedicine {
  user_id: string;
  owner_name: string;
  member_id: string | null;
  name: string;
  dosage: string | null;
  for_person: string | null;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose: number | null;
  dose_times: string | null;
  created_at?: string | null;
  category?: string | null;
  is_recurring?: boolean | null;
  is_private?: boolean | null;
}

export async function buildFamilySnapshot(
  sb: SupabaseClient,
  userId: string,
  famRes: { data: unknown },
  dataErrors: Array<{ source: string }>,
  SOURCE_LABELS: Record<string, string>,
) {
  // ─── جولة العيلة: المهام والأهداف والتسبيحة كلها family-scoped ───
  // الموديل لازم يشوفها دايمًا (مش بس لما يسأل query_family) عشان يتابع أطفال
  // العميل ومهامهم وأشجارهم بنفسه. لو مفيش عيلة → family block بيبقى null ببساطة.
  const famMembership = (famRes.data ?? null) as { family_id: string; role: string; alias: string; balance: number; savings_goal: number; daily_limit: number | null; weekly_limit: number | null; last_seen_at: string | null } | null;
  // خصوصية البيت (م٧.٩، قرار المالك ٢٧/١١ و٤/١٢، من غير فلاج): أرقام «أنا» (`mine`) بالتفصيل، وأي فرد تاني
  // اسم ودور ومعرّفات وحالة اتصال بس — رصيده وهدفه وأشجاره مابتتقراش أصلاً، فمابتوصلش لأي برومبت ولا موديل.
  // المشاركة الصريحة (zad_family_shares) للأدوية تتعرض هنا بـowner_name وmember_id بعد التحقق من الموافقة.
  let family: {
    mine: { role: string; alias: string; balance: number; savings_goal: number };
    members: Array<{ member_id: string | null; user_id: string | null; alias: string; role: string; online_now: boolean; relation_unknown?: boolean }>;
    chores: Array<{ title: string; due: string | null; reward: number; done: boolean }>;
    goals: Array<{ target: number; current: number; month: string; reward: string | null }>;
    tasbiha: Array<{ name: string; level: number; score: number; clicks: number; streak: number; mature: boolean }>;
  } | null = null;
  // بند 34.2 — ملاحظات شاركها فرد تاني في العيلة (remember(share_with_family=true)).
  // مستبعد ملاحظات العميل نفسه (neq user_id) عشان ما تتكررش — دي أصلاً بترجع من
  // memRes العادية تحت.
  let familySharedMemory: MemoryRow[] = [];
  let familyPollList: PollSummary[] = [];
  let householdMembers: HouseholdMemberSnapshot[] = [];
  const relations: PersonRelationSnapshot[] = [];
  const sharedMedicines: SharedFamilyMedicine[] = [];
  /** Family members whose medicines this user may not see: asked about them, Zad says so instead of «nothing is recorded». */
  const medicinesNotShared: string[] = [];

  const householdPromise = Promise.resolve(
    sb.from("zad_household_members")
      .select("id,display_name,kind,relation,birth_year,linked_user_id,person_id,family_member_id")
      .eq("user_id", userId).is("archived_at", null).limit(30),
  ).catch(() => ({ data: [], error: null }));
  const memberRelPromise = Promise.resolve(
    sb.from("zad_member_relations")
      .select("member_id,relation,label,source")
      .eq("owner_id", userId).limit(30),
  ).catch(() => ({ data: [], error: null }));

  if (famMembership?.family_id) {
    const familyId = famMembership.family_id;
    // القاصر: مهامه هو بس، ومن غير أهداف العيلة المالية (نفس minor_own_chores_only وminor_blind_budget).
    const minor = await isMinorAccount(sb, userId, famMembership.role);
    let myMemberId: string | null = null;
    if (minor) {
      const { data: me } = await sb.from("family_members").select("id")
        .eq("family_id", familyId).eq("user_id", userId).maybeSingle();
      myMemberId = (me as { id?: string } | null)?.id ?? null;
    }
    const choresQuery = () => {
      const q = sb.from("family_chores").select("title,assigned_to,due_date,reward_amount,is_completed")
        .eq("family_id", familyId);
      return (minor ? q.eq("assigned_to", myMemberId!) : q).order("created_at", { ascending: false }).limit(40);
    };
    const scope = await loadFamilyScope(sb, userId, familyId);
    const [membersRes, choresRes, goalsRes, tasRes, kidsPlacesRes, familyChatRes, personsRes, householdRes, memberRelRes] = await Promise.all([
      sb.from("family_members").select("id,user_id,role,alias,last_seen_at").eq("family_id", familyId).limit(20),
      minor && !myMemberId ? Promise.resolve({ data: [], error: null }) : choresQuery(),
      minor ? Promise.resolve({ data: [], error: null }) : sb.from("family_goals")
        .select("target_amount,current_amount,month_year,reward_suggestion")
        .eq("family_id", familyId).order("created_at", { ascending: false }).limit(12),
      // أشجار التسبيحة فردية (family_tasbiha.user_id): بتاعة العميل بس.
      sb.from("family_tasbiha").select("tree_name,level,score,total_clicks,streak_days,is_mature,last_tasbih_at")
        .eq("family_id", familyId).eq("user_id", userId).order("last_tasbih_at", { ascending: false, nullsFirst: false }).limit(10),
      // «الولد فين؟» — نطاقات الأولاد اللي وافقوا (20261003110000): آخر دخول/خروج بس، مش مكان.
      sb.rpc("zad_family_zone_status", { p_viewer: userId }),
      // شات العيلة (20261003120000): آخر ٢٤ ساعة من اللي وافقوا إن زاد يقرا رسايلهم بس.
      sb.rpc("zad_family_chat_for_brain", { p_viewer: userId }),
      Promise.resolve(
        sb.from("zad_persons").select("id,display_name,kind,birth_year,linked_user_id")
          .eq("household_id", familyId).is("archived_at", null).limit(50),
      ).catch(() => ({ data: [], error: null })),
      householdPromise,
      memberRelPromise,
    ]);
    // 9.3: ميزان مهام البيت للكبار بس (القاصر بيشوف مهامه هو).
    const loadRes = minor ? { data: [], error: null } : await Promise.resolve(
      sb.from("family_chores").select("assigned_to,completed_by,is_completed,minutes").eq("family_id", familyId)
        .or(`is_completed.eq.false,completed_at.gte.${new Date(Date.now() - 7 * 86_400_000).toISOString()}`).limit(300),
    ).catch(() => ({ data: [], error: null }));
    // تصويت العيلة: صفوف التصويت، والأفراد بمعرّفاتهم (الأصوات بالمعرّف)، ومين موافق إن زاد يقرا رسايله.
    const [pollRowsRes, pollMembersRes, pollConsentRes] = await Promise.all([
      sb.from("chat_messages").select("id,sender_id,metadata,created_at")
        .eq("family_id", familyId).eq("message_type", "POLL")
        .gte("created_at", new Date(Date.now() - 14 * 86_400_000).toISOString())
        .order("created_at", { ascending: false }).limit(8),
      sb.from("family_members").select("id,alias,user_id,role").eq("family_id", familyId).limit(20),
      sb.from("zad_family_chat_consent").select("user_id").eq("family_id", familyId),
    ]);
    // M2.1: الملاحظات المتشاركة والأدوية بالموافقة بتعدّي من بوابة العيلة الواحدة (القاصر مايشوفش حد، والبالغ بموافقة صاحبه).
    familySharedMemory = await sharedFacts<MemoryRow & { user_id?: string }>(sb, scope);
    familyPollList = pollRowsRes.error ? [] : pollSummaries({
      rows: (pollRowsRes.data ?? []) as PollRow[],
      members: (pollMembersRes.data ?? []) as PollMember[],
      me: userId,
      consentingUserIds: new Set(((pollConsentRes.data ?? []) as Array<{ user_id: string }>).map((c) => c.user_id)),
    });
    for (const [name, res] of [["family_chores", choresRes], ["family_goals", goalsRes], ["family_tasbiha", tasRes]] as const) {
      const err = (res as any)?.error;
      if (err) {
        console.error(`[zad-brain] SNAPSHOT SOURCE FAILED: ${name} — ${String((err as any).message ?? err)}`);
        dataErrors.push({ source: SOURCE_LABELS[name] ?? name });
      }
    }
    // 9.2: حد موافقة المسؤولين الاتنين (family_groups.two_ok_above)، للكبار بس، ولو القراءة فشلت يتسكت عنه.
    const twoOkRes = minor ? null : await Promise.resolve(
      sb.from("family_groups").select("two_ok_above").eq("id", familyId).maybeSingle(),
    ).catch(() => null);
    const twoOk = Number((twoOkRes?.data as { two_ok_above?: unknown } | null)?.two_ok_above);
    const isOnline = (ls: string | null) => {
      if (!ls) return false;
      const t = Date.parse(ls);
      return Number.isFinite(t) && (Date.now() - t) < 5 * 60000;
    };
    const memberRows = (membersRes.data ?? []) as Array<{
      id?: string | null; user_id?: string | null; role?: string | null; alias?: string | null; last_seen_at?: string | null;
    }>;
    const memberNames = new Map(memberRows.map((m) => [String(m.user_id), m.alias ?? ""]));
    // أربع قرايات مستقلة: سوا، مش ورا بعض.
    const [alarmAsks, requests, agentAsks, hints] = await Promise.all([
      pendingAlarmAsks(sb, userId, memberNames).catch(() => []),
      pendingRequests(sb, userId, memberNames).catch(() => []),
      pendingAgentAsks(sb, userId, memberNames).catch(() => []),
      familyHintLines(sb, userId, memberNames, !minor && memberRows.length > 1).catch(() => ({})),
    ]);
    const load = choreLoad(memberRows, (loadRes.error ? [] : loadRes.data ?? []) as LoadChore[], userId);
    family = {
      mine: {
        role: famMembership.role, alias: famMembership.alias,
        balance: famMembership.balance ?? 0, savings_goal: famMembership.savings_goal ?? 0,
      },
      members: memberRows.map((m) => ({
        member_id: m.id ?? null,
        user_id: m.user_id ?? null,
        alias: m.alias ?? "",
        role: m.role ?? "member",
        online_now: isOnline(m.last_seen_at ?? null),
      })),
      chores: ((choresRes.data ?? []) as any[]).map((c) => ({
        title: c.title, due: c.due_date ?? null, reward: c.reward_amount ?? 0, done: !!c.is_completed,
      })),
      ...(load.length ? { chore_load: load } : {}),
      ...(Number.isFinite(twoOk) && twoOk > 0 ? { two_ok_above: twoOk } : {}),
      goals: ((goalsRes.data ?? []) as any[]).map((g) => ({
        target: g.target_amount ?? 0, current: g.current_amount ?? 0,
        month: g.month_year ?? "", reward: g.reward_suggestion ?? null,
      })),
      tasbiha: ((tasRes.data ?? []) as any[]).map((t) => ({
        name: t.tree_name ?? "", level: t.level ?? 1, score: t.score ?? 0,
        clicks: t.total_clicks ?? 0, streak: t.streak_days ?? 0, mature: !!t.is_mature,
      })),
      ...kidsPlaces(kidsPlacesRes),
      ...familyChat(familyChatRes),
      // تصويت العيلة (familyPolls.ts، 20261004130000): المفتوح واللي اتقفل آخر ١٤ يوم.
      ...(familyPollList.length ? { polls: familyPollList } : {}),
      // 8.4: طلب منبه من فرد تاني مستني ردّه (ZAD_FAMILY_MESH + ZAD_NATIVE_ALARM).
      ...(alarmAsks.length ? { alarm_asks: alarmAsks } : {}),
      ...(requests.length ? { requests } : {}),
      ...(agentAsks.length ? { agent_asks: agentAsks } : {}),
      ...hints,
    };

    householdMembers = ((householdRes as { data?: unknown[] | null })?.data ?? []).map((h: any) => ({
      id: h.id,
      name: h.display_name ?? "",
      kind: h.kind ?? "adult",
      relation: h.relation ?? null,
      birth_year: h.birth_year ?? null,
      linked_user_id: h.linked_user_id ?? null,
      person_id: h.person_id ?? null,
      ...(h.family_member_id ? { family_member_id: h.family_member_id } : {}),
    }));

    const persons = ((personsRes as { data?: unknown[] | null })?.data ?? []) as Array<{
      id: string; display_name?: string | null; kind?: string | null; birth_year?: number | null; linked_user_id?: string | null;
    }>;
    const personById = new Map(persons.map((p) => [p.id, p]));
    const memberByUserId = new Map(memberRows.filter((m) => m.user_id).map((m) => [m.user_id as string, m]));
    const viewerPerson = persons.find((p) => p.linked_user_id === userId);
    const personRelRes = viewerPerson
      ? await Promise.resolve(
        sb.from("zad_person_relations").select("person_id,relation,label,source")
          .eq("viewer_person_id", viewerPerson.id).limit(50),
      ).catch(() => ({ data: [], error: null }))
      : { data: [], error: null };

    const seenRelationUsers = new Set<string>();
    for (const pr of ((personRelRes as { data?: unknown[] | null })?.data ?? []) as Array<{
      person_id: string; relation: string; label?: string | null; source?: string | null;
    }>) {
      const target = personById.get(pr.person_id);
      const uid = target?.linked_user_id ?? null;
      const member = uid ? memberByUserId.get(uid) : undefined;
      if (uid) seenRelationUsers.add(uid);
      relations.push({
        person_id: pr.person_id,
        ...(uid ? { user_id: uid } : {}),
        ...(member?.id ? { member_id: member.id } : {}),
        name: (target?.display_name ?? "").trim() || (pr.label ?? "").trim() || (member?.alias ?? "").trim(),
        relation: pr.relation,
        label: pr.label ?? null,
        source: pr.source ?? "user",
        ...(target?.kind ? { kind: target.kind } : {}),
        ...(target?.birth_year != null ? { birth_year: target.birth_year } : {}),
      });
    }
    for (const mr of ((memberRelRes as { data?: unknown[] | null })?.data ?? []) as Array<{
      member_id: string; relation: string; label?: string | null; source?: string | null;
    }>) {
      if (!mr.member_id || seenRelationUsers.has(mr.member_id)) continue;
      seenRelationUsers.add(mr.member_id);
      const member = memberByUserId.get(mr.member_id);
      const person = persons.find((p) => p.linked_user_id === mr.member_id);
      relations.push({
        ...(person?.id ? { person_id: person.id } : {}),
        user_id: mr.member_id,
        ...(member?.id ? { member_id: member.id } : {}),
        name: (person?.display_name ?? "").trim() || (mr.label ?? "").trim() || (member?.alias ?? "").trim(),
        relation: mr.relation,
        label: mr.label ?? null,
        source: mr.source ?? "user",
        ...(person?.kind ? { kind: person.kind } : {}),
        ...(person?.birth_year != null ? { birth_year: person.birth_year } : {}),
      });
    }

    if (!minor) {
      const consentingOwners = scope.members
        .filter((m) => m.id !== userId && m.consent.medicines === true && scope.can(m.id, "medicines", { medicinePrivate: false }))
        .map((m) => m.id).filter((id) => memberByUserId.has(id));
      for (const m of scope.members) {
        if (m.id === userId || consentingOwners.includes(m.id)) continue;
        const name = (relations.find((r) => r.user_id === m.id)?.name ?? "").trim() || (memberByUserId.get(m.id)?.alias ?? "").trim();
        if (name) medicinesNotShared.push(name);
      }
      if (consentingOwners.length > 0) {
        const medResults = await Promise.all(
          consentingOwners.map((ownerId) =>
            Promise.resolve(
              sb.from("zad_pharmacy_items")
                .select("name,dosage,for_person,remaining_quantity,daily_dose_count,units_per_dose,dose_times,created_at,category,is_recurring,is_private")
                .eq("user_id", ownerId).limit(50),
            )
              .then((res: { data?: unknown[] | null; error?: unknown }) => ({ ownerId, rows: (res?.data ?? []) as any[] }))
              .catch(() => ({ ownerId, rows: [] as any[] }))
          ),
        );
        for (const { ownerId, rows } of medResults) {
          const member = memberByUserId.get(ownerId);
          const rel = relations.find((r) => r.user_id === ownerId);
          const hh = householdMembers.find((h) => h.linked_user_id === ownerId || (member?.id && h.family_member_id === member.id));
          const ownerName = (rel?.name && rel.name.trim()) || (hh?.name && hh.name.trim()) || (member?.alias && member.alias.trim()) || "فرد من العيلة";
          const ownerMemberId = member?.id ?? hh?.id ?? null;
          // The service key bypasses RLS: a medicine its owner keeps private must never reach a relative's prompt.
          for (const m of rows.filter((r) => r.is_private !== true)) {
            sharedMedicines.push({
              user_id: ownerId,
              owner_name: ownerName,
              member_id: ownerMemberId,
              name: m.name,
              dosage: m.dosage ?? null,
              for_person: m.for_person ?? null,
              remaining_quantity: m.remaining_quantity ?? null,
              daily_dose_count: m.daily_dose_count ?? null,
              units_per_dose: m.units_per_dose ?? null,
              dose_times: m.dose_times ?? null,
              created_at: m.created_at ?? null,
              category: m.category ?? null,
              is_recurring: m.is_recurring ?? null,
              is_private: m.is_private ?? null,
            });
          }
        }
      }
    }
  } else {
    const [householdRes, memberRelRes] = await Promise.all([householdPromise, memberRelPromise]);
    householdMembers = ((householdRes as { data?: unknown[] | null })?.data ?? []).map((h: any) => ({
      id: h.id,
      name: h.display_name ?? "",
      kind: h.kind ?? "adult",
      relation: h.relation ?? null,
      birth_year: h.birth_year ?? null,
      linked_user_id: h.linked_user_id ?? null,
      person_id: h.person_id ?? null,
      ...(h.family_member_id ? { family_member_id: h.family_member_id } : {}),
    }));
    for (const mr of ((memberRelRes as { data?: unknown[] | null })?.data ?? []) as Array<{
      member_id: string; relation: string; label?: string | null; source?: string | null;
    }>) {
      if (!mr.member_id) continue;
      relations.push({
        user_id: mr.member_id,
        name: (mr.label ?? "").trim(),
        relation: mr.relation,
        label: mr.label ?? null,
        source: mr.source ?? "user",
      });
    }
  }

  // فرد من غير صلة محفوظة بيتعلّم عليه، عشان الموديل يسأل مرة بدل ما يخمّن.
  if (family) {
    const related = new Set([
      ...relations.map((r) => r.user_id),
      ...householdMembers.filter((h) => h.relation).flatMap((h) => [h.linked_user_id, h.family_member_id]),
    ].filter(Boolean));
    family.members = family.members.map((m) =>
      m.user_id && m.user_id !== userId && !related.has(m.user_id) && !(m.member_id && related.has(m.member_id))
        ? { ...m, relation_unknown: true }
        : m
    );
  }

  // ملاحظات العيلة بتتعرض سطور من sharedFactLines (مرتّبة ومن غير تكرار)، مش صفوف خام.
  const familyFactLines = sharedFactLines(familySharedMemory.map((m) => ({ note: m.note, shared_by: m.shared_by ?? "", last_seen: m.last_seen, evidence_count: m.evidence_count })));
  return { family, familySharedMemory, familyFactLines, familyPollList, householdMembers, relations, sharedMedicines, medicinesNotShared };
}
