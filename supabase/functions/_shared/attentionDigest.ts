export type HeldItem = { title: string; topic?: string };

function toArabicIndic(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/\d/g, (d) => digits[parseInt(d, 10)]);
}

export function digestLine(items: HeldItem[], max = 3): string | null {
  if (!items || items.length === 0) {
    return null;
  }

  const seenTitles = new Set<string>();
  const groups: string[] = [];
  const seenGroups = new Set<string>();

  for (const item of items) {
    if (!item.title || seenTitles.has(item.title)) {
      continue;
    }
    seenTitles.add(item.title);

    const rawLabel = (item.topic && item.topic.trim() !== "") ? item.topic : item.title;
    const label = rawLabel.trim();

    if (!seenGroups.has(label)) {
      seenGroups.add(label);
      const formattedLabel = label.length > 30 ? label.slice(0, 30) + "…" : label;
      groups.push(formattedLabel);
    }
  }

  if (groups.length === 0) {
    return null;
  }

  const effectiveMax = Math.max(0, max);
  const shown = groups.slice(0, effectiveMax);
  const remaining = groups.length - shown.length;

  let result = `فاتك النهارده: ${shown.join("، ")}`;
  if (remaining > 0) {
    result += ` و${toArabicIndic(remaining)} كمان`;
  }

  return result;
}
