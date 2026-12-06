// بلد الحساب وصوت زاد المختار، قبل أي توليد صوت. القرايتين مستقلتين فبيتقروا مع بعض (بند ٢٧):
// كانوا ورا بعض، وده رحلة داتابيز زيادة على كل مقطع صوت العميل مستنيه.

import { voiceCountry } from "./dialect.ts";
import { type ZadVoiceGender, zadVoiceGender } from "./zadVoice.ts";

type Row = Record<string, unknown> | null;

/** اللي محتاجينه من supabase-js. `any` على الباني: نوع SupabaseClient الكامل بيوقّع deno check (TS2589). */
export interface VoiceAccountDb {
  // deno-lint-ignore no-explicit-any
  from(table: string): any;
}

/**
 * فشل قراية البلد = من غير لهجة، وفشل قراية «ملفي» = صوت البنت — عمره ما بيرمي. لهجة «ملفي»
 * بتكسب على بلد الحساب (ZAD_PLAN ١٠.١٦، `voiceCountry`).
 */
export async function loadVoiceAccount(
  db: VoiceAccountDb,
  userId: string,
): Promise<{ country: string | null; voice: ZadVoiceGender }> {
  const read = async (table: string, columns: string, key: string): Promise<{ ok: boolean; row: Row }> => {
    try {
      const { data } = await db.from(table).select(columns).eq(key, userId).maybeSingle() as { data: unknown };
      return { ok: true, row: (data as Row) ?? null };
    } catch (_e) {
      return { ok: false, row: null };
    }
  };
  const [account, profile] = await Promise.all([
    read("zad_users", "country", "id"),
    read("zad_customer_profile", "zad_voice,dialect", "user_id"),
  ]);
  const country = (account.row?.country as string | null | undefined) ?? null;
  if (!profile.ok) return { country, voice: "female" };
  return {
    country: voiceCountry(country, profile.row?.dialect as string | null | undefined),
    voice: zadVoiceGender(profile.row?.zad_voice as string | null | undefined),
  };
}
