export type Trip = { from: string; to: string; city: string }; // dates yyyy-mm-dd, inclusive
export type LifeEvent = {
  date: string;
  title: string;
  person: string | null;
  kind: "exam" | "doctor" | "refill" | "other";
};
export type TripCheck = { clashes: LifeEvent[]; question: string };

function toArabicDigits(str: string): string {
  return str.replace(/\d/g, (d) => String.fromCharCode(0x0660 + Number(d)));
}

function formatDM(dateStr: string): string {
  const s = dateStr.slice(0, 10);
  const parts = s.includes("-") ? s.split("-") : s.split("/");
  const month = parseInt(parts[1], 10);
  const day = parseInt(parts[2], 10);
  return toArabicDigits(`${day}/${month}`);
}

export function tripClash(trip: Trip, events: LifeEvent[]): TripCheck {
  let fromDate = trip.from.slice(0, 10);
  let toDate = trip.to.slice(0, 10);

  if (toDate < fromDate) {
    const temp = fromDate;
    fromDate = toDate;
    toDate = temp;
  }

  const kindOrder: Record<string, number> = {
    exam: 0,
    doctor: 1,
    refill: 2,
  };

  const clashes = events
    .filter((e) => {
      if (e.kind === "other") return false;
      const d = e.date.slice(0, 10);
      return d >= fromDate && d <= toDate;
    })
    .sort((a, b) => {
      const dA = a.date.slice(0, 10);
      const dB = b.date.slice(0, 10);
      if (dA !== dB) return dA < dB ? -1 : 1;

      const kA = kindOrder[a.kind] ?? 99;
      const kB = kindOrder[b.kind] ?? 99;
      if (kA !== kB) return kA - kB;

      return a.title < b.title ? -1 : a.title > b.title ? 1 : 0;
    });

  if (clashes.length === 0) {
    return {
      clashes: [],
      question: `رايح ${trip.city} لوحدك ولا مع حد؟`,
    };
  }

  const fromDM = formatDM(fromDate);
  const toDM = formatDM(toDate);

  const first = clashes[0];
  let what = "";
  if (first.kind === "exam") {
    what = first.person ? `امتحان ${first.person}` : "امتحان";
  } else if (first.kind === "doctor") {
    what = first.person ? `ميعاد دكتور ${first.person}` : "ميعاد دكتور";
  } else if (first.kind === "refill") {
    what = first.person ? `تجديد دوا ${first.person}` : "تجديد دوا";
  }

  let question = "";
  if (clashes.length === 1) {
    question = `رحلة ${trip.city} من ${fromDM} لـ${toDM} فيها ${what}. نرتّب إزاي؟`;
  } else {
    const k = toArabicDigits(String(clashes.length - 1));
    question = `رحلة ${trip.city} من ${fromDM} لـ${toDM} فيها ${what} و${k} حاجات تانية. نرتّب إزاي؟`;
  }

  return { clashes, question };
}
