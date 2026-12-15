export type Level = "light" | "full";
export type Prayer = { name: "fajr" | "dhuhr" | "asr" | "maghrib" | "isha"; at: string };
export type Notice = { at: string; title: string; sound: boolean };

const ARABIC_NAMES: Record<Prayer["name"], string> = {
  fajr: "الفجر",
  dhuhr: "الظهر",
  asr: "العصر",
  maghrib: "المغرب",
  isha: "العشاء",
};

const TEN_MINUTES_MS = 10 * 60 * 1000;

export function prayerNotices(
  enabled: boolean | null,
  level: Level | null,
  prayers: Prayer[],
  quietFajr: boolean,
): Notice[] {
  if (enabled !== true) {
    return [];
  }

  const effectiveLevel: Level = level ?? "light";
  const notices: Notice[] = [];

  for (const prayer of prayers) {
    const timeMs = Date.parse(prayer.at);
    if (Number.isNaN(timeMs)) {
      continue;
    }

    const nameArabic = ARABIC_NAMES[prayer.name];
    if (!nameArabic) {
      continue;
    }

    if (effectiveLevel === "full") {
      const beforeDate = new Date(timeMs - TEN_MINUTES_MS);
      notices.push({
        at: beforeDate.toISOString(),
        title: `صلاة ${nameArabic} بعد ١٠ دقايق`,
        sound: false,
      });

      const atDate = new Date(timeMs);
      const isFajr = prayer.name === "fajr";
      notices.push({
        at: atDate.toISOString(),
        title: `حان وقت صلاة ${nameArabic}`,
        sound: isFajr && quietFajr ? false : true,
      });
    } else {
      const atDate = new Date(timeMs);
      notices.push({
        at: atDate.toISOString(),
        title: `حان وقت صلاة ${nameArabic}`,
        sound: false,
      });
    }
  }

  notices.sort((a, b) => a.at.localeCompare(b.at));
  return notices;
}
