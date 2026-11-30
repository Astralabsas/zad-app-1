// familyRelay.ts — منطق خالص للتوجيه المباشر لشريك العيلة وسؤال مخزونه (E24.1a، docs/agent/E24_PHASE1_SPEC.md).
// مفيش I/O هنا: الأعضاء من zad_family_partners، والموافقة من zad_family_share_granted(.., 'pantry')، والعدّ من السيرفر.

import { KIN_ROLES } from "./familyMembers.ts";
import { normalizeAr } from "./amazonNeeds.ts";

export interface FamilyPartner {
  userId: string;
  memberId: string;
  alias: string | null;
  role: string | null;
  /** تليجرام لو متربط (bound_at مش null). */
  chatId: number | null;
}

export type PartnerResolution =
  | { kind: "ok"; partner: FamilyPartner }
  | { kind: "none" }
  | { kind: "ambiguous"; candidates: FamilyPartner[] };

const same = (a: string | null | undefined, b: string) => normalizeAr(a ?? "") === b && b !== "";

/**
 * الشريك اللي [hint] بتشاور عليه (اسم/alias/صلة). أكتر من واحد يطابق ⇒ ambiguous ومايخمنش (زي pickKinMember).
 * hint فاضي: شريك واحد بس ⇒ هو، أكتر ⇒ ambiguous.
 */
export function resolvePartner(partners: readonly FamilyPartner[], hint: string | null | undefined): PartnerResolution {
  if (partners.length === 0) return { kind: "none" };
  const h = normalizeAr(hint ?? "");
  if (h === "") {
    return partners.length === 1 ? { kind: "ok", partner: partners[0] } : { kind: "ambiguous", candidates: [...partners] };
  }
  const byName = partners.filter((p) => same(p.alias, h));
  const kin = Object.entries(KIN_ROLES).find(([k]) => normalizeAr(k) === h)?.[1];
  const byRole = partners.filter((p) => p.role !== null && (same(p.role, h) || (kin?.includes(p.role) ?? false)));
  const matches = byName.length > 0 ? byName : byRole;
  if (matches.length === 0) return { kind: "none" };
  if (matches.length > 1) return { kind: "ambiguous", candidates: matches };
  return { kind: "ok", partner: matches[0] };
}

/** سقف التوجيه المباشر اليومي لكل مرسل — مستقل عن DAILY_NOTIFICATION_PUSH_CAP (نفس القيمة). */
export const RELAY_DAILY_CAP = 12;

export type RelayDecision = "send" | "not_allowed" | "capped" | "no_partner" | "ambiguous";

/**
 * [pantryGranted]: true/false لطلب فحص المخزون (موافقة 'pantry')، و null لرسالة عادية مش بتفحص مخزون.
 * الترتيب: مفيش شريك ثم ambiguous ثم مش مسموح ثم سقف اليوم.
 */
export function decideRelay(
  args: { partner: PartnerResolution; pantryGranted: boolean | null; dailyCount: number; cap: number },
): RelayDecision {
  if (args.partner.kind === "none") return "no_partner";
  if (args.partner.kind === "ambiguous") return "ambiguous";
  if (args.pantryGranted === false) return "not_allowed";
  if (args.dailyCount >= args.cap) return "capped";
  return "send";
}

export interface PantryRow { item_name: string; quantity: number | null }

const stem = (s: string) => normalizeAr(s).split(" ").filter((w) => w !== "").map((w) => (w.startsWith("ال") && w.length > 3 ? w.slice(2) : w));

/** موجود لو في صف بنفس الاسم (بعد التطبيع وشيل «ال») وكميته > 0، غير كده missing. */
export function pantryAnswer(rows: readonly PantryRow[], item: string): "available" | "missing" {
  const want = stem(item).join(" ");
  if (want === "") return "missing";
  const found = rows.some((r) => stem(r.item_name).join(" ") === want && Number(r.quantity ?? 0) > 0);
  return found ? "available" : "missing";
}
