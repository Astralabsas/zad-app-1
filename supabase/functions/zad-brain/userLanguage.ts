// userLanguage.ts — لغة نص السيرفر (إشعارات وغيرها) لكل شخص: ui_language اللي اختارها في التطبيق،
// وإلا لهجته (TR/EN في zad_customer_profile.dialect)، وإلا العربي. تليجرام لسه بيحوّل TR إلى EN (botDialect.ts).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export type UserLanguage = "ar" | "en" | "tr";

/** منطق خالص: ui_language ثم dialect ثم "ar". قيمة غير معروفة تتتجاهل. */
export function pickLanguage(uiLanguage: unknown, dialect: unknown): UserLanguage {
  const ui = typeof uiLanguage === "string" ? uiLanguage.trim().toLowerCase() : "";
  if (ui === "ar" || ui === "en" || ui === "tr") return ui;
  const d = typeof dialect === "string" ? dialect.trim().toUpperCase() : "";
  if (d === "EN") return "en";
  if (d === "TR") return "tr";
  return "ar";
}

export async function userLanguage(sb: SupabaseClient, userId: string): Promise<UserLanguage> {
  const [u, p] = await Promise.all([
    sb.from("zad_users").select("ui_language").eq("id", userId).maybeSingle(),
    sb.from("zad_customer_profile").select("dialect").eq("user_id", userId).maybeSingle(),
  ]);
  return pickLanguage((u.data as { ui_language?: string | null } | null)?.ui_language,
    (p.data as { dialect?: string | null } | null)?.dialect);
}
