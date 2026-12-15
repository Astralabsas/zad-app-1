export type Trip = { from: string; to: string; city: string };
export type LifeEvent = {
  date: string;
  title: string;
  person: string | null;
  kind: "exam" | "doctor" | "refill" | "other";
};
export type TripCheck = { clashes: LifeEvent[]; question: string };

function toArabicDigits(val: string | number): string {
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(val).replace(/\d/g, (d) => arabicDigits[Number(d)]);
}

function formatDateDM(dateStr: string): string {
  const [, month, day] = dateStr.slice(0, 10).split("-");
  const dayNum = parseInt(day, 10);
  const monthNum = parseInt(month, 10);
  return `${toArabicDigits(dayNum)}/${toArabicDigits(monthNum)}`;
}

function getWhat(event: LifeEvent): string {
  const labelMap: Record<"exam" | "doctor" | "refill", string> = {
    exam: "امتحان",
    doctor: "موعد طبيب",
    refill: "تجديد دواء",
  };
  const base = labelMap[event.kind as "exam" | "doctor" | "refill"] ?? "";
  return event.person ? `${base} ${event.person}` : base;
}

export function tripClash(trip: Trip, events: LifeEvent[]): TripCheck {
  let fromStr = trip.from.slice(0, 10);
  let toStr = trip.to.slice(0, 10);

  if (toStr < fromStr) {
    [fromStr, toStr] = [toStr, fromStr];
  }

  const clashes = events.filter((e) => {
    if (e.kind === "other") return false;
    const d = e.date.slice(0, 10);
    return d >= fromStr && d <= toStr;
  });

  const KIND_ORDER: Record<string, number> = {
    exam: 0,
    doctor: 1,
    refill: 2,
  };

  clashes.sort((a, b) => {
    const dateA = a.date.slice(0, 10);
    const dateB = b.date.slice(0, 10);
    if (dateA !== dateB) {
      return dateA < dateB ? -1 : 1;
    }
    const kindA = KIND_ORDER[a.kind] ?? 99;
    const kindB = KIND_ORDER[b.kind] ?? 99;
    if (kindA !== kindB) {
      return kindA - kindB;
    }
    return a.title.localeCompare(b.title, "ar");
  });

  if (clashes.length === 0) {
    return {
      clashes: [],
      question: `مسافر إلى ${trip.city} وحدك أو مع أحد؟`,
    };
  }

  const fromDM = formatDateDM(fromStr);
  const toDM = formatDateDM(toStr);
  const what = getWhat(clashes[0]);

  if (clashes.length === 1) {
    return {
      clashes,
      question: `رحلة ${trip.city} من ${fromDM} لـ${toDM} فيها ${what}. كيف نرتّبها؟`,
    };
  }

  const k = toArabicDigits(clashes.length - 1);
  return {
    clashes,
    question: `رحلة ${trip.city} من ${fromDM} لـ${toDM} فيها ${what} و${k} أمور أخرى. كيف نرتّبها؟`,
  };
}
