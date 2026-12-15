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

function toArabicIndic(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/\d/g, (d) => digits[Number(d)]);
}

export function travelKit(meds: Med[], tripDays: number): Kit {
  const effectiveDays = Math.max(1, tripDays);

  const lines: KitLine[] = meds
    .filter((med) => med.dosesPerDay > 0)
    .map((med) => {
      const need = Math.ceil(med.dosesPerDay * (effectiveDays + 2));
      const short = Math.max(0, need - med.unitsLeft);
      const note = med.cold ? "محتاج شنطة تبريد" : null;
      return {
        name: med.name,
        owner: med.owner,
        need,
        short,
        note,
      };
    });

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
    const shortCount = lines.filter((l) => l.short > 0).length;
    if (shortCount === 0) {
      summary = "كل الأدوية كفاية للرحلة.";
    } else {
      summary = `${toArabicIndic(shortCount)} أدوية محتاجة تتجاب قبل السفر.`;
    }
  }

  return { lines, summary };
}
