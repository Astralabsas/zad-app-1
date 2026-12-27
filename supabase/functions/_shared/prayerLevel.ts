export type Level = "light" | "full";
export type Prayer = {
  name: "fajr" | "dhuhr" | "asr" | "maghrib" | "isha";
  at: string; // ISO string
};
export type Notice = {
  at: string; // ISO string
  title: string;
  sound: boolean;
};

const arabicNames: Record<Prayer["name"], string> = {
  fajr: "الفجر",
  dhuhr: "الظهر",
  asr: "العصر",
  maghrib: "المغرب",
  isha: "العشاء",
};

function parseDate(s: string): Date | null {
  const d = new Date(s);
  return isNaN(d.getTime()) ? null : d;
}

/**
 * Generate prayer notices based on user settings.
 *
 * @param enabled  true if prayer mode is on, otherwise no notices
 * @param level    "light" or "full"; null defaults to "light"
 * @param prayers  list of prayers with ISO timestamps
 * @param quietFajr if true, fajr notices never have sound
 * @returns sorted array of notices
 */
export function prayerNotices(
  enabled: boolean | null,
  level: Level | null,
  prayers: Prayer[],
  quietFajr: boolean,
): Notice[] {
  if (enabled !== true) return [];

  const effectiveLevel: Level = level ?? "light";

  const notices: Notice[] = [];

  for (const p of prayers) {
    const prayerDate = parseDate(p.at);
    if (!prayerDate) continue; // skip invalid dates

    const nameAr = arabicNames[p.name];

    // main notice at prayer time
    const mainNotice: Notice = {
      at: prayerDate.toISOString(),
      title: `حان وقت صلاة ${nameAr}`,
      sound: !(quietFajr && p.name === "fajr") && effectiveLevel === "full",
    };
    notices.push(mainNotice);

    if (effectiveLevel === "full") {
      // 10‑minute‑before notice
      const beforeDate = new Date(prayerDate.getTime() - 10 * 60 * 1000);
      const beforeNotice: Notice = {
        at: beforeDate.toISOString(),
        title: `صلاة ${nameAr} بعد ١٠ دقايق`,
        sound: false,
      };
      notices.push(beforeNotice);
    }
  }

  // sort by ISO string (lexicographic order matches chronological order)
  notices.sort((a, b) => (a.at < b.at ? -1 : a.at > b.at ? 1 : 0));
  return notices;
}
