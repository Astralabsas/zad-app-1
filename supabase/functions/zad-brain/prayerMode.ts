// prayerMode.ts — «وضع الصلاة» (ZAD_ECOSYSTEM_PLAN 4.20 أ، قرار المالك ١٤/١٢): اختيار صريح مش افتراض.
// zad_users.prayer_mode: null = لسه ماتسألش، true = مفعّل، false = مش دلوقتي. العقل مابيبادرش بتذكير تسبيح
// ولا إفطار/صلاة إلا لو true. الرد على سؤال مباشر عن المواقيت مش بيعدّي من هنا (دايماً مسموح).

/** اللحظات اللي بتبادر بنداء ديني من العقل. */
export const PRAYER_NUDGE_MOMENTS: ReadonlySet<string> = new Set(["tasbiha_reminder", "iftar_soon"]);

/** true بس لو العميل فعّل الوضع صراحةً. */
export function prayerModeOn(value: unknown): boolean {
  return value === true;
}

/** قراية الوضع. أي فشل = false (أحسن من نداء في غير محله). */
export async function loadPrayerMode(
  sb: { from: (t: string) => any },
  userId: string,
): Promise<boolean> {
  try {
    const { data } = await sb.from("zad_users").select("prayer_mode").eq("id", userId).maybeSingle();
    return prayerModeOn((data as { prayer_mode?: unknown } | null)?.prayer_mode);
  } catch {
    return false;
  }
}
