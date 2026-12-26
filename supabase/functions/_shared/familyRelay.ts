// familyRelay.ts — منطق خالص للتوجيه المباشر لشريك العيلة وسؤال مخزونه (E24.1a، docs/agent/E24_PHASE1_SPEC.md).
// مفيش I/O هنا: الأعضاء من zad_family_partners، والموافقة من zad_family_share_granted(.., 'pantry')، والعدّ من السيرفر.

import { resolveKin } from "./kinship.ts";
import { normalizeAr } from "./amazonNeeds.ts";

export interface FamilyPartner {
  userId: string;
  memberId: string;
  alias: string | null;
  role: string | null;
  /** الصلة اللي المرسل حفظها لهذا الفرد (zad_member_relations / zad_person_relations)، واللقب. */
  relation?: string | null;
  label?: string | null;
  /** أسماء بديلة للفرد (من zad_household_members / zad_persons / zad_customer_profile). */
  aliases?: readonly string[];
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

function partnerMatchesName(p: FamilyPartner, h: string): boolean {
  return same(p.alias, h) || same(p.label, h) || (p.aliases ?? []).some((a) => same(a, h));
}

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
  const byName = partners.filter((p) => partnerMatchesName(p, h));
  if (byName.length > 0) {
    return byName.length > 1 ? { kind: "ambiguous", candidates: byName } : { kind: "ok", partner: byName[0] };
  }
  const asKinList = partners.map((p) => ({
    userId: p.userId,
    name: p.alias ?? "",
    relation: p.relation ?? null,
    label: p.label ?? null,
    aliases: p.aliases,
    householdRole: p.householdRole ?? p.role,
  }));
  // الاسم > الصلة المحفوظة > المستنتجة من دور المتكلم (kinship.ts). كلمة الدور نفسها (mother…) بتتطابق على الدورين.
  const kin = resolveKin(h, asKinList, speakerRole);
  if (kin.kind === "ok") return { kind: "ok", partner: partners.find((p) => p.userId === kin.candidate.userId)! };
  if (kin.kind === "ambiguous") {
    return { kind: "ambiguous", candidates: partners.filter((p) => kin.candidates.some((c) => c.userId === p.userId)) };
  }
  const roleHit = (r: string | null | undefined) => r != null && same(r, h);
  const matches = partners.filter((p) => roleHit(p.householdRole) || roleHit(p.role));
  if (matches.length === 1) return { kind: "ok", partner: matches[0] };
  if (matches.length > 1) return { kind: "ambiguous", candidates: matches };

  // جملة مركّبة زي «ماما اللي هي موني» أو «ماما موني»: كل كلمة أو اسم جواها بيتفحص. لو كلهم بيشاوروا على نفس الشريك ⇒ ok.
  const tokens = h.split(" ").filter((t) => t.length >= 2);
  if (tokens.length > 1) {
    const tokenHits = new Map<string, FamilyPartner>();
    for (const tok of tokens) {
      const sub = resolveKin(tok, asKinList, speakerRole);
      if (sub.kind === "ok") {
        const hit = partners.find((p) => p.userId === sub.candidate.userId);
        if (hit) tokenHits.set(hit.userId, hit);
      } else if (sub.kind === "ambiguous") {
        for (const c of sub.candidates) {
          const hit = partners.find((p) => p.userId === c.userId);
          if (hit) tokenHits.set(hit.userId, hit);
        }
      }
    }
    if (tokenHits.size === 1) return { kind: "ok", partner: [...tokenHits.values()][0] };
    // لو أكتر من مرشح ظهر في الكلمات (مثلاً كلمة قرابة عامة + اسم واضح)، الاسم الصريح في الجملة يحسم.
    if (tokenHits.size > 1) {
      const namedHits = [...tokenHits.values()].filter((p) =>
        tokens.some((tok) => partnerMatchesName(p, tok))
      );
      if (namedHits.length === 1) return { kind: "ok", partner: namedHits[0] };
      return { kind: "ambiguous", candidates: [...tokenHits.values()] };
    }
  }
  return { kind: "none" };
}

// A message that waits for an answer: «؟», a question word, «تقدري…», or «ممكن/عندك…» at its start.
const ASKS = new RegExp(
  "(?:^|\\s)(?:مين|امتي|متي|فين|وين|ليه|ليش|ازاي|كيف|كام|كم|هل|[هحب]?ت(?:قدر|عرف)(?:ي|وا|و)?)(?=\\s|$|[،,.!])|^(?:ممكن|ينفع|عندك|عندكم|معاك|معاكم)(?=\\s)",
);
export const isQuestion = (text: string): boolean => /[؟?]/.test(text) || ASKS.test(normalizeAr(text));

/** «مين فيهم» in a question to several people is «مين فيكم» to them. */
export const toSeveral = (text: string): string => text.replace(/(?<!\p{L})([وف]?(?:في|من|عند|معا))هم(?!\p{L})/gu, "$1كم");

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
