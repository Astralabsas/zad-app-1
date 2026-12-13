// familyRelay.ts — منطق خالص للتوجيه المباشر لشريك العيلة وسؤال مخزونه (E24.1a، docs/agent/E24_PHASE1_SPEC.md).
// مفيش I/O هنا: الأعضاء من zad_family_partners، والموافقة من zad_family_share_granted(.., 'pantry')، والعدّ من السيرفر.

import { resolveKin } from "./kinship.ts";
import { normalizeAr } from "./amazonNeeds.ts";

export interface FamilyPartner {
  userId: string;
  memberId: string;
  alias: string | null;
  role: string | null;
  /** الصلة اللي المرسل حفظها لهذا الفرد (zad_member_relations)، واللقب. */
  relation?: string | null;
  label?: string | null;
  /** دور الفرد في البيت من zad_customer_profile (mother/father/wife/husband…)، ممكن ينقص لو مفيش صف. */
  householdRole?: string | null;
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
export function resolvePartner(
  partners: readonly FamilyPartner[], hint: string | null | undefined, speakerRole?: string | null,
): PartnerResolution {
  if (partners.length === 0) return { kind: "none" };
  const h = normalizeAr(hint ?? "");
  if (h === "") {
    return partners.length === 1 ? { kind: "ok", partner: partners[0] } : { kind: "ambiguous", candidates: [...partners] };
  }
  const byName = partners.filter((p) => same(p.alias, h));
  if (byName.length > 0) {
    return byName.length > 1 ? { kind: "ambiguous", candidates: byName } : { kind: "ok", partner: byName[0] };
  }
  // الاسم > الصلة المحفوظة > المستنتجة من دور المتكلم (kinship.ts). كلمة الدور نفسها (mother…) بتتطابق على الدورين.
  const kin = resolveKin(h, partners.map((p) => ({
    userId: p.userId, name: p.alias ?? "", relation: p.relation ?? null, label: p.label ?? null, householdRole: p.householdRole ?? p.role,
  })), speakerRole);
  if (kin.kind === "ok") return { kind: "ok", partner: partners.find((p) => p.userId === kin.candidate.userId)! };
  if (kin.kind === "ambiguous") {
    return { kind: "ambiguous", candidates: partners.filter((p) => kin.candidates.some((c) => c.userId === p.userId)) };
  }
  const roleHit = (r: string | null | undefined) => r != null && same(r, h);
  const matches = partners.filter((p) => roleHit(p.householdRole) || roleHit(p.role));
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

// ── E24.2: التنبيه الاستباقي للشريك (نقص مخزون صاحب البيت) ─────────────────────────────────

/** سقف تنبيهات الشريك في ٢٤ ساعة لكل شريك (مستقل عن RELAY_DAILY_CAP=12). */
export const PARTNER_ALERT_DAILY_CAP = 2;
/** بادئة dedupe_key في app_notifications اللي بتميّز تنبيه الشريك (مفيش عمود type/metadata هناك). */
export const PARTNER_ALERT_KEY_PREFIX = "partner_pantry:";
export const PARTNER_ALERT_MAX_ITEMS = 3;

export type PartnerAlertDecision = "send" | "not_allowed" | "capped" | "quiet" | "muted";

/** الترتيب: مفيش موافقة pantry ثم كتم ثم ساعات هدوء الشريك ثم السقف. */
export function decidePartnerAlert(
  args: { granted: boolean; sentLast24h: number; quiet: boolean; muted: boolean; cap: number },
): PartnerAlertDecision {
  if (!args.granted) return "not_allowed";
  if (args.muted) return "muted";
  if (args.quiet) return "quiet";
  if (args.sentLast24h >= args.cap) return "capped";
  return "send";
}

/** عنوان تنبيه الشريك بلغة المستلم. */
export function partnerAlertTitle(lang: "ar" | "en" | "tr" = "ar"): string {
  return lang === "en" ? "Running low at the family home" : lang === "tr" ? "Aile evinde eksikler var" : "ناقص في بيت العيلة";
}

/** نص قصير «<الاسم> ناقص عنده: أ، ب، ج» (أقصى ٣ أصناف، من غير تكرار) بلغة المستلم. null لو مفيش أصناف. */
export function partnerAlertText(
  ownerAlias: string | null | undefined, items: readonly string[], lang: "ar" | "en" | "tr" = "ar",
): string | null {
  const seen = new Set<string>();
  const shown: string[] = [];
  for (const raw of items) {
    const name = raw.trim();
    const key = normalizeAr(name);
    if (!key || seen.has(key)) continue;
    seen.add(key);
    shown.push(name);
    if (shown.length >= PARTNER_ALERT_MAX_ITEMS) break;
  }
  if (shown.length === 0) return null;
  const who = (ownerAlias ?? "").trim();
  if (lang === "en") return `${who || "Someone at home"} is low on: ${shown.join(", ")}`;
  if (lang === "tr") return `${who || "Evdeki biri"} şunlardan az kaldı: ${shown.join(", ")}`;
  return `${who || "حد من البيت"} ناقص عنده: ${shown.join("، ")}`;
}

/** مفتاح فريد لكل (شريك، صاحب مخزون، لحظة): unique(user_id, dedupe_key) في app_notifications. */
export function partnerAlertKey(ownerId: string, nowMs: number): string {
  return `${PARTNER_ALERT_KEY_PREFIX}${ownerId}:${nowMs}`;
}
