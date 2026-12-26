// E24.2: بعد ما صاحب المخزون يتبعتله تنبيه الريستوك، الشريك اللي وافق على 'pantry' بيوصله «<الاسم> ناقص عنده: ...».
// القرار في familyRelay.ts (decidePartnerAlert). هنا الـI/O بس، من ورا port عشان التست. من غير جدول جديد:
// تنبيه الشريك = صف app_notifications بـdedupe_key يبدأ بـ«partner_pantry:» (مفيش عمود type/metadata هناك)، وبيتعدّ منه سقف ٢٤ ساعة.
// الصنف الواحد مابيتكررش للشريك قبل ٣ أيام لأن planRestockAlert بيستبعد اللي اتسجّل في zad_restock_alert_log لصاحب المخزون.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import {
  decidePartnerAlert,
  type FamilyPartner,
  PARTNER_ALERT_DAILY_CAP,
  PARTNER_ALERT_KEY_PREFIX,
  partnerAlertKey,
  partnerAlertText,
  partnerAlertTitle,
} from "../familyRelay.ts";
import { type FamilyScope, loadFamilyScope } from "../familyScope.ts";
import { pickLanguage } from "../../zad-brain/userLanguage.ts";
import { type AlertHold, inFastingWindow, isQuietHourIn, localHourIn, quietWindowOf } from "../../zad-brain/shared.ts";
import { wordFor } from "../notifyWording.ts";

export interface PartnerPrefs {
  tz: string;
  sleepBed: string | null;
  sleepWake: string | null;
  muted: boolean;
  hold?: AlertHold | null;
  /** لغة المستلم (ui_language، وإلا لهجته)؛ غايبة = عربي. */
  lang?: "ar" | "en" | "tr";
}

export interface PartnerAlertPort {
  partners(ownerId: string): Promise<FamilyPartner[]>;
  ownerAlias(ownerId: string): Promise<string | null>;
  pantryGranted(viewerId: string, ownerId: string): Promise<boolean>;
  prefs(partnerId: string): Promise<PartnerPrefs>;
  sentSince(partnerId: string, sinceIso: string): Promise<number>;
  insert(row: { user_id: string; title: string; message: string; bot_push: true; dedupe_key: string }): Promise<string | null>;
}

export const PARTNER_ALERT_TITLE = "ناقص في بيت العيلة";

/** بيرجّع عدد التنبيهات اللي اتبعتت وإحصاء الأسباب. مابيرميش: فشل شريك مايوقفش الباقي. */
export async function alertPartnersOfShortage(
  port: PartnerAlertPort,
  ownerId: string,
  items: readonly string[],
  nowMs: number,
): Promise<Record<string, number>> {
  const stats: Record<string, number> = {};
  const bump = (k: string) => (stats[k] = (stats[k] ?? 0) + 1);
  const alias = await port.ownerAlias(ownerId);
  if (!partnerAlertText(alias, items)) return stats;
  const sinceIso = new Date(nowMs - 24 * 3600_000).toISOString();
  for (const partner of await port.partners(ownerId)) {
    try {
      // الموافقة الأول: من غيرها مانقرأش حاجة تانية عن الشريك ولا نتسرّب.
      const granted = await port.pantryGranted(partner.userId, ownerId);
      if (!granted) {
        bump("partner_not_allowed");
        continue;
      }
      const prefs = await port.prefs(partner.userId);
      const verdict = decidePartnerAlert({
        granted,
        muted: prefs.muted,
        quiet: isQuietHourIn(localHourIn(prefs.tz, nowMs), quietWindowOf(prefs.sleepBed, prefs.sleepWake)) ||
          inFastingWindow(prefs.tz, nowMs, prefs.hold),
        sentLast24h: await port.sentSince(partner.userId, sinceIso),
        cap: PARTNER_ALERT_DAILY_CAP,
      });
      if (verdict !== "send") {
        bump(`partner_${verdict}`);
        continue;
      }
      const err = await port.insert({
        user_id: partner.userId,
        title: partnerAlertTitle(prefs.lang),
        message: partnerAlertText(alias, items, prefs.lang)!,
        bot_push: true,
        dedupe_key: partnerAlertKey(ownerId, nowMs),
      });
      if (err) throw new Error(err);
      bump("partner_sent");
    } catch (e) {
      bump("partner_failed");
      console.error("[restock-alerts] partner alert failed:", (e as Error).message);
    }
  }
  return stats;
}

export function supabasePartnerAlertPort(sb: SupabaseClient): PartnerAlertPort {
  const scopes = new Map<string, Promise<FamilyScope>>(); // بوابة القراية الواحدة: تحميلة لكل مشاهد
  return {
    async partners(ownerId) {
      const { data } = await sb.rpc("zad_family_partners", { p_user: ownerId });
      return ((data ?? []) as Array<{ user_id: string; member_id: string; alias: string | null; role: string | null; household_role?: string | null; chat_id: number | string | null }>)
        .map((r) => ({
          userId: r.user_id,
          memberId: r.member_id,
          alias: r.alias,
          role: r.role,
          householdRole: r.household_role ?? null,
          chatId: r.chat_id === null ? null : Number(r.chat_id),
        }));
    },
    async ownerAlias(ownerId) {
      const { data } = await sb.from("family_members").select("alias").eq("user_id", ownerId).eq("is_home", true).limit(1).maybeSingle();
      const alias = (data as { alias?: string | null } | null)?.alias?.trim();
      if (alias) return alias;
      const { data: prof } = await sb.from("zad_customer_profile").select("preferred_name").eq("user_id", ownerId).maybeSingle();
      return (prof as { preferred_name?: string | null } | null)?.preferred_name ?? null;
    },
    async pantryGranted(viewerId, ownerId) {
      let sc = scopes.get(viewerId);
      if (!sc) scopes.set(viewerId, sc = loadFamilyScope(sb, viewerId));
      return (await sc).grants(ownerId, "pantry");
    },
    async prefs(partnerId) {
      const { data } = await sb.from("zad_users").select("country,timezone,ui_language,sleep_bed,sleep_wake,alert_hold_from,alert_hold_to,alert_hold_until").eq("id", partnerId).maybeSingle();
      const u = data as { country?: string | null; timezone?: string | null; ui_language?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } & AlertHold | null;
      const { data: tz } = await sb.rpc("zad_market_timezone", { p_country: u?.country ?? null });
      const { count } = await sb.from("zad_memory").select("id", { count: "exact", head: true })
        .eq("user_id", partnerId).eq("subject_kind", "restock_alert").gt("suppress_until", new Date().toISOString());
      const own = typeof u?.timezone === "string" && u.timezone ? u.timezone : null;
      const { data: prof } = await sb.from("zad_customer_profile").select("dialect").eq("user_id", partnerId).maybeSingle();
      const lang = pickLanguage(u?.ui_language, (prof as { dialect?: string | null } | null)?.dialect);
      return { lang, tz: own ?? (typeof tz === "string" && tz ? tz : "Africa/Cairo"), sleepBed: u?.sleep_bed ?? null, sleepWake: u?.sleep_wake ?? null, muted: (count ?? 0) > 0, hold: u ?? null };
    },
    async sentSince(partnerId, sinceIso) {
      const { count } = await sb.from("app_notifications").select("id", { count: "exact", head: true })
        .eq("user_id", partnerId).like("dedupe_key", `${PARTNER_ALERT_KEY_PREFIX}%`).gte("created_at", sinceIso);
      return count ?? 0;
    },
    async insert(row) {
      const { error } = await sb.from("app_notifications").insert({ ...row, ...await wordFor(sb, row.user_id, row.title, row.message) });
      return error ? error.message : null;
    },
  };
}
