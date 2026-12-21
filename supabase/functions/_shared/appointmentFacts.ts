export interface ApptRow {
  title: string;
  starts_at: string;
  status: string;
  private?: boolean | null;
}

export interface Fact {
  note: string;
  source: string;
  at: string;
}

const CAIRO = new Intl.DateTimeFormat("en-GB", {
  timeZone: "Africa/Cairo", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23",
});

export function appointmentFacts(
  rows: readonly ApptRow[],
  nowMs: number,
  max = 3,
): Fact[] {
  const fourteenDaysMs = 14 * 24 * 60 * 60 * 1000;
  const endMs = nowMs + fourteenDaysMs;

  return rows
    .filter((r) => {
      const t = new Date(r.starts_at).getTime();
      return (
        r.status === "upcoming" &&
        r.private !== true &&
        !isNaN(t) &&
        t >= nowMs &&
        t <= endMs
      );
    })
    .sort((a, b) =>
      new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime()
    )
    .slice(0, max)
    .map((r) => {
      // Africa/Cairo, so Egypt's summer time (UTC+3) is right too.
      const p = Object.fromEntries(CAIRO.formatToParts(new Date(r.starts_at)).map((x) => [x.type, x.value]));
      const [dd, mm, hh, mi] = [p.day, p.month, p.hour === "24" ? "00" : p.hour, p.minute];

      return {
        note: `${r.title.trim()} يوم ${dd}/${mm} الساعة ${hh}:${mi}`,
        source: "مواعيده",
        at: r.starts_at,
      };
    });
}
