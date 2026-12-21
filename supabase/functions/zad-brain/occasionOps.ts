// م٢.٤: مناسبة (عيد، رمضان...) ⇒ مهام بصاحب بالغ من مسؤوليات البيت، وكل مهمة طلب معلّق عند صاحبها.
// مفيش حاجة بتتنفّذ أو بتتشرى: الطلب بيعدّي من execRemindMember (errand) وبيستنى نعم من صاحبه، وopsApproval هو البوابة.
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import { type Holder, type Occasion, occasionPlan } from "../_shared/occasionPlan.ts";
import { opsApproval } from "../_shared/opsApproval.ts";
import { execRemindMember, type HandoffPort } from "./execMemberHandoff.ts";

export const OCCASION_KINDS: readonly Occasion[] = ["eid", "ramadan", "birthday", "school_start"];
/** «جهّز للعيد» والموديل نسي kind (فحص الإنتاج ٢١/١٢: الخطة طلعت والمهام ماتبعتتش). عيد الميلاد مش «عيد». */
export function occasionKindFrom(text: string): Occasion | undefined {
  const t = text.replace(/[أإآ]/g, "ا").replace(/ة/g, "ه");
  if (/رمضان/.test(t)) return "ramadan";
  if (/(^|\s|ل|ال)عيد(?!\s*(ميلاد|جواز|زواج))|الفطر|الاضحي|الاضحى/.test(t)) return "eid";
  if (/المدارس|المدرسه|الدراسه/.test(t)) return "school_start";
  return undefined;
}

const PLAN_DOMAIN: Record<string, string> = { house_money: "money", groceries: "shopping", appointments: "schedule" };

export interface OpsPort extends HandoffPort {
  /** مسؤوليات البيت كله السارية: [{user_id, domain}]. بترمي لو القراية فشلت. */
  holds(familyId: string): Promise<Array<{ user_id: string; domain: string }>>;
}

/** null = ماقدرتش أقرا البيانات (الخطة النصية بس). */
export async function proposeOccasionOps(kind: Occasion, userId: string, port: OpsPort, nowMs = Date.now()): Promise<string | null> {
  try {
    const home = await port.household(userId);
    if (!home?.sender.familyId) return null;
    const holds = await port.holds(home.sender.familyId);
    const all = [home.sender, ...home.members.filter((m) => m.userId !== userId)];
    const holders: Holder[] = all.map((m) => ({
      userId: m.userId, minor: isMinorMeshMember(m),
      domains: holds.filter((h) => h.user_id === m.userId).map((h) => PLAN_DOMAIN[h.domain]).filter(Boolean),
    }));
    const lines: string[] = [];
    for (const t of occasionPlan(kind, holders)) {
      const label = `${t.title} (قبلها بـ${t.daysBefore} يوم)`;
      if (!t.ownerId) { lines.push(`- ${label}: ${t.why}`); continue; }
      const gate = opsApproval({ kind: "occasion_task", forUserId: t.ownerId, byUserId: userId }, { autoLimitEgp: 0, approverIds: [t.ownerId] });
      if (gate.ok) { lines.push(`- ${label}: عليك انت`); continue; }
      const owner = all.find((m) => m.userId === t.ownerId);
      if (!owner?.alias || !gate.approverIds.includes(t.ownerId)) { lines.push(`- ${label}: ${t.why}`); continue; }
      const r = await execRemindMember(userId, { to: owner.alias, text: `روح جهّز ${t.title}` }, port, nowMs);
      lines.push(`- ${label}: ${r.startsWith("scheduled") ? `طلب معلّق عند ${owner.alias} لحد ما يوافق` : `ماتبعتش (${r.slice(0, 80)})`}`);
    }
    return `خطة التشغيل (مفيش حاجة اتنفّذت، كل طلب مستني موافقة صاحبه):\n${lines.join("\n")}`;
  } catch {
    return null;
  }
}
