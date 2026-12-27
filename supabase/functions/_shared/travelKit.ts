export type Med = {
  name: string;
  owner: string | null;
  dosesPerDay: number;
  unitsLeft: number;
  cold: boolean;
};

export type KitLine = {
  name: string;
  owner: string | null;
  need: number;
  short: number;
  note: string | null;
};

export type Kit = {
  lines: KitLine[];
  summary: string;
};

export function travelKit(meds: Med[], tripDays: number): Kit {
  const actualTripDays = tripDays < 1 ? 1 : tripDays;
  const lines: KitLine[] = [];

  for (const med of meds) {
    if (med.dosesPerDay <= 0) {
      continue;
    }

    const need = Math.ceil(med.dosesPerDay * (actualTripDays + 2));
    const short = Math.max(0, need - med.unitsLeft);
    const note = med.cold ? "محتاج شنطة تبريد" : null;

    lines.push({
      name: med.name,
      owner: med.owner,
      need,
      short,
      note,
    });
  }

  lines.sort((a, b) => {
    if (b.short !== a.short) {
      return b.short - a.short;
    }
    return a.name.localeCompare(b.name);
  });

  let summary: string;
  if (lines.length === 0) {
    summary = "مفيش أدوية محتاجة تحضير.";
  } else {
    const shortCount = lines.filter((line) => line.short > 0).length;
    if (shortCount === 0) {
      summary = "كل الأدوية كفاية للرحلة.";
    } else {
      const arabicDigits = shortCount
        .toString()
        .replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
      summary = `${arabicDigits} أدوية محتاجة تتجاب قبل السفر.`;
    }
  }

  return { lines, summary };
}
