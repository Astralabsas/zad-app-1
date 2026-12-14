// prayerMode.ts — «وضع الصلاة» (ZAD_ECOSYSTEM_PLAN 4.20 أ، قرار المالك ١٤/١٢): اختيار صريح مش افتراض.
// zad_users.prayer_mode: null = لسه ماتسألش، true = مفعّل، false = مش دلوقتي. العقل مابيبادرش بتذكير تسبيح
// ولا إفطار/صلاة لو false صراحةً (null = لسه ماتسألش = السلوك الحالي، true = مفعّل). الرد على سؤال مباشر عن المواقيت مش بيعدّي من هنا (دايماً مسموح).

/** اللحظات اللي بتبادر بنداء ديني من العقل. */
export const PRAYER_NUDGE_MOMENTS: ReadonlySet<string> = new Set(["tasbiha_reminder", "iftar_soon"]);

/** بيتقفل بس لو العميل قال «مش دلوقتي» صراحةً. null (لسه ماتسألش) = زي ما كان، عشان اللي عنده تطبيق قديم مايتقطعش. */
export function prayerModeOn(value: unknown): boolean {
  return value !== false;
}

/** قراية الوضع. أي فشل = false (أحسن من نداء في غير محله). */
// shortcut: قراءة فاشلة بتسكّت التنبيه مرة، تتعاد في اللحظة الجاية.
export async function loadPrayerMode(
  sb: { from: (t: string) => any },
  userId: string,
): Promise<boolean> {
  try {
    const { data } = await sb.from("zad_users").select("prayer_mode").eq("id", userId).maybeSingle();
    return prayerModeOn((data as { prayer_mode?: unknown } | null)?.prayer_mode ?? null);
  } catch {
    return false;
  }
}
