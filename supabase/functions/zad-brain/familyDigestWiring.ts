// P2.8: توصيل موجز الصبح لكل فرد (`_shared/or/memberMorningDigest.ts`) بالكرون. خلف ZAD_FAMILY_DIGEST (مقفول افتراضياً: صفر قراية وصفر إشعار).
// الشكل: كرون `family-morning-digest` ⇐ action `run_family_digest` في zad-brain ⇐ هنا. لكل عيلة فيها فردين بحساب أو أكتر:
// البنود المرشحة (مهام البيت المتأخرة + أدوية قربت تخلص) ⇐ مصفوفة الرؤية بموافقات المشاهد ده بالذات ⇐ ميزانية الانتباه ⇐ إشعار واحد.
// مرة واحدة في اليوم لكل فرد (zad_family_digest_log، unique user+date): الصف بيتحجز قبل الإرسال، فتكرار الكرون مابيبعتش تاني.
// القراية كلها بمفتاح الخدمة، فالمصفوفة هي الحماية الوحيدة (مش RLS) — assembleFamilyDigests هي الدالة اللي بتفلتر.

import { doseSize } from "../_shared/or/pharmacyStock.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import {
  buildMemberDigest,
  type DigestItem,
} from "../_shared/or/memberMorningDigest.ts";
import type {
  Domain,
  Person,
  Subject,
} from "../_shared/or/visibilityMatrix.ts";
import { makeFamilyScope } from "../_shared/familyScope.ts";
import { allPages } from "../_shared/allPages.ts";
import { inChunks } from "../_shared/inChunks.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";

export const FAMILY_DIGEST_FLAG = "ZAD_FAMILY_DIGEST";
export const DEFAULT_DIGEST_BUDGET = 3;
/** دوا يخلص في ٣ أيام أو أقل = بند. */
export const MEDICINE_DAYS_LEFT = 3;

export function familyDigestEnabled(
  get: (k: string) => string | undefined,
): boolean {
  const v = (get(FAMILY_DIGEST_FLAG) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

export interface MemberRow {
  id: string;
  family_id: string | null;
  user_id: string | null;
  role: string | null;
  alias: string | null;
  child_mode?: boolean | null;
}
export interface ChoreRow {
  id: string;
  assigned_to: string;
  title: string;
  due_date: string | null;
  is_completed: boolean;
}
export interface MedicineRow {
  id: string;
  user_id: string;
  name: string;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose?: number | null;
  is_private: boolean | null;
}
export interface ShareRow {
  owner_id: string;
  viewer_id: string;
  scope: string;
  status: string;
}

export interface FamilyDigestInput {
  members: readonly MemberRow[];
  /** user_id لحسابات أفراد البيت القاصرين (zad_household_members kind=child المربوطين بحساب). */
  householdMinors: readonly string[];
  chores: readonly ChoreRow[];
  medicines: readonly MedicineRow[];
  shares: readonly ShareRow[];
  today: string;
  budget?: number;
}

export interface FamilyDigest {
  userId: string;
  title: string;
  body: string;
  itemIds: string[];
}

const SCOPE_TO_DOMAIN: Readonly<Record<string, Domain>> = {
  tasks: "tasks",
  spending: "spending",
  medicines: "medicines",
};

function daysLeft(m: MedicineRow): number | null {
  const q = Number(m.remaining_quantity);
  const d = Math.max(1, Number(m.daily_dose_count) || 1) * doseSize(m.units_per_dose).units;
  return Number.isFinite(q) ? Math.floor(q / d) : null;
}

/** دالة نقية: من الصفوف لإشعارات الصبح. أي فرد بدون بنود ظاهرة له مايطلعلوش إشعار. */
export function assembleFamilyDigests(
  input: FamilyDigestInput,
): FamilyDigest[] {
  const minorIds = new Set(input.householdMinors);
  const withUser = input.members.filter((m) => m.user_id && m.family_id);
  const persons = new Map<string, Person & { alias: string }>(); // بمفتاح user_id
  for (const m of withUser) {
    persons.set(m.user_id!, {
      id: m.user_id!,
      minor: m.child_mode === true || m.role === "child" || minorIds.has(m.user_id!),
      guardian: m.role === "admin",
      familyId: m.family_id,
      alias: (m.alias ?? "").trim() || "حد من البيت",
    });
  }
  const userOfMember = new Map(
    withUser.map((m) => [m.id, m.user_id!] as const),
  );

  const items: DigestItem[] = [];
  for (const c of input.chores) {
    const uid = userOfMember.get(c.assigned_to);
    const subject = uid ? persons.get(uid) : undefined;
    if (
      !subject || c.is_completed || !c.due_date ||
      c.due_date.slice(0, 10) > input.today
    ) continue;
    items.push({
      id: `chore:${c.id}`,
      subject,
      domain: "tasks",
      value: 6,
      cost: 1,
      text: `${c.title}`, // الاسم بيتحط عند التركيب (بحسب مين بيقرا)
    });
  }
  for (const m of input.medicines) {
    const subject = persons.get(m.user_id);
    const left = daysLeft(m);
    if (!subject || left === null || left > MEDICINE_DAYS_LEFT) continue;
    items.push({
      id: `med:${m.id}`,
      subject: { ...subject, medicinePrivate: m.is_private === true },
      domain: "medicines",
      value: 8,
      cost: 1,
      critical: left <= 1,
      text: left <= 0 ? `${m.name} خلص` : !doseSize(m.units_per_dose).known ? `${m.name} قرب يخلص، ومش معروف بيكفي كام يوم` : `${m.name} باقي منه ${left} يوم`,
    });
  }

  const byId = new Map(items.map((i) => [i.id, i]));
  const out: FamilyDigest[] = [];
  for (const viewer of persons.values()) {
    // القرار من بوابة القراية الواحدة: نفس الصفوف المحمّلة مرة واحدة للكل، مفيش استعلام لكل فرد.
    const scope = makeFamilyScope({
      viewerId: viewer.id,
      familyId: viewer.familyId,
      memberRows: [...persons.values()].filter((p) => p.familyId === viewer.familyId).map((p) => ({
        user_id: p.id, role: p.minor ? "child" : p.guardian ? "admin" : "member", alias: p.alias, family_id: p.familyId,
      })),
      minorIds,
      shareRows: input.shares.filter((s) => s.viewer_id === viewer.id && s.status === "granted" && SCOPE_TO_DOMAIN[s.scope])
        .map((s) => ({ owner_id: s.owner_id, scope: SCOPE_TO_DOMAIN[s.scope] })),
      restIds: [],
      degraded: false,
    });
    const d = buildMemberDigest(
      viewer,
      items,
      {},
      input.budget ?? DEFAULT_DIGEST_BUDGET,
      (i) => scope.can(i.subject.id, i.domain, { medicinePrivate: (i.subject as Subject).medicinePrivate }),
    );
    if (!d.send.length) continue;
    const lines = d.send.map((i) => {
      const who = (i.subject as Subject).id === viewer.id
        ? "عليك"
        : persons.get(i.subject.id)?.alias ?? "حد من البيت";
      const what = i.domain === "medicines" ? "دوا" : "مهمة";
      return `• ${what} ${who === "عليك" ? "عليك" : `عند ${who}`}: ${i.text}`;
    });
    out.push({
      userId: viewer.id,
      title: "صباح الخير من البيت",
      body: lines.join("\n"),
      itemIds: d.send.map((i) => byId.get(i.id)!.id),
    });
  }
  return out;
}

export type DigestPush = (
  userId: string,
  title: string,
  body: string,
) => Promise<string>;
export interface FamilyDigestSummary {
  families: number;
  recipients: number;
  sent: number;
  skipped: number;
}

/** I/O: بيقرا، بيجمّع، بيحجز اليوم لكل فرد، وبيبعت. مابيرميش على فرد واحد وقع. */
export async function runFamilyDigest(
  sb: SupabaseClient,
  push: DigestPush,
  now: Date = new Date(),
  run: RunPart = {},
): Promise<FamilyDigestSummary> {
  const today = now.toISOString().slice(0, 10);
  const { data: mrows } = await allPages<MemberRow>((from, to) =>
    sb.from("family_members").select("id,family_id,user_id,role,alias,child_mode")
      .not("user_id", "is", null).not("family_id", "is", null).order("id").range(from, to)
  );
  // By family, so a family is never split between runs.
  const families = new Set(accountsOfPart([...new Set((mrows ?? []).map((m) => m.family_id!))], run.part, run.parts));
  const members = (mrows ?? []).filter((m) => families.has(m.family_id!));
  const perFamily = new Map<string, number>();
  for (const m of members) {
    perFamily.set(m.family_id!, (perFamily.get(m.family_id!) ?? 0) + 1);
  }
  const shared = members.filter((m) => (perFamily.get(m.family_id!) ?? 0) > 1);
  if (!shared.length) {
    return { families: 0, recipients: 0, sent: 0, skipped: 0 };
  }
  const userIds = [...new Set(shared.map((m) => m.user_id!))];
  const memberIds = shared.map((m) => m.id);
  const [chores, meds, shares, hh] = await Promise.all([
    inChunks<ChoreRow>(memberIds, (ids, from, to) =>
      sb.from("family_chores").select("id,assigned_to,title,due_date,is_completed")
        .in("assigned_to", ids).eq("is_completed", false).order("id").range(from, to)),
    inChunks<MedicineRow>(userIds, (ids, from, to) =>
      sb.from("zad_pharmacy_items").select("id,user_id,name,remaining_quantity,daily_dose_count,units_per_dose,is_private")
        .in("user_id", ids).order("id").range(from, to)),
    inChunks<ShareRow>(userIds, (ids, from, to) =>
      sb.from("zad_family_shares").select("owner_id,viewer_id,scope,status")
        .eq("status", "granted").in("viewer_id", ids).order("id").range(from, to)),
    inChunks<{ linked_user_id: string | null }>(userIds, (ids, from, to) =>
      sb.from("zad_household_members").select("linked_user_id")
        .eq("kind", "child").is("archived_at", null).in("linked_user_id", ids).order("id").range(from, to)),
  ]);
  const digests = assembleFamilyDigests({
    members: shared,
    householdMinors: hh.map((r) => r.linked_user_id ?? "").filter(Boolean),
    chores,
    medicines: meds,
    shares,
    today,
  });
  let sent = 0;
  let skipped = 0;
  for (const d of digests) {
    try {
      // حجز اليوم قبل الإرسال: لو الصف موجود (كرون اتكرر) مفيش رجوع بصف.
      const { data: claimed } = await sb.from("zad_family_digest_log")
        .upsert(
          {
            user_id: d.userId,
            digest_date: today,
            item_ids: d.itemIds,
            title: d.title,
            body: d.body,
          },
          { onConflict: "user_id,digest_date", ignoreDuplicates: true },
        )
        .select("user_id");
      if (!claimed?.length) {
        skipped++;
        continue;
      }
      const status = await push(d.userId, d.title, d.body);
      await sb.from("zad_family_digest_log").update({ status }).eq(
        "user_id",
        d.userId,
      ).eq("digest_date", today);
      if (status === "sent") sent++;
      else skipped++;
    } catch (e) {
      console.error(
        "[family_digest] failed for one member:",
        (e as Error).message,
      );
      skipped++;
    }
  }
  return {
    families: new Set(shared.map((m) => m.family_id)).size,
    recipients: digests.length,
    sent,
    skipped,
  };
}
