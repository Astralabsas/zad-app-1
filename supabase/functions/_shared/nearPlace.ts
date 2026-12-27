export type PlaceKind = "pharmacy" | "supermarket" | "home" | "work" | "school";
export type Med = { name: string; owner: string | null; daysLeft: number };
export type Need = { item: string };               // open shopping list items

function toArabicDigits(val: number | string): string {
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(val).replace(/[0-9]/g, (d) => arabicDigits[Number(d)]);
}

export function nearPlace(
  kind: PlaceKind,
  meds: Med[],
  needs: Need[],
  lastNudgeAt: string | null,
  now: string
): string | null {
  if (lastNudgeAt) {
    const lastTime = new Date(lastNudgeAt).getTime();
    const nowTime = new Date(now).getTime();
    if (!isNaN(lastTime) && !isNaN(nowTime)) {
      const diff = nowTime - lastTime;
      const SIX_HOURS_MS = 6 * 60 * 60 * 1000;
      if (diff >= 0 && diff <= SIX_HOURS_MS) {
        return null;
      }
    }
  }

  if (kind === "home" || kind === "work" || kind === "school") {
    return null;
  }

  if (kind === "pharmacy") {
    const validMeds = meds
      .filter((m) => m.daysLeft <= 3)
      .sort((a, b) => {
        if (a.daysLeft !== b.daysLeft) {
          return a.daysLeft - b.daysLeft;
        }
        if (a.name < b.name) return -1;
        if (a.name > b.name) return 1;
        return 0;
      });

    if (validMeds.length === 0) {
      return null;
    }

    const first = validMeds[0];
    const daysStr = toArabicDigits(first.daysLeft);
    const medDesc = first.daysLeft <= 0
      ? "خلص النهارده"
      : `فاضله ${daysStr} يوم`;

    const firstMedSentence = first.owner
      ? `إنت جنب الصيدلية، ودوا ${first.owner} (${first.name}) ${medDesc}`
      : `إنت جنب الصيدلية، و${first.name} ${medDesc}`;

    if (validMeds.length === 1) {
      return `${firstMedSentence}.`;
    }

    const remainingCount = validMeds.length - 1;
    const remainingStr = toArabicDigits(remainingCount);
    return `${firstMedSentence} و${remainingStr} أدوية تانية قربت تخلص.`;
  }

  if (kind === "supermarket") {
    if (needs.length === 0) {
      return null;
    }

    const items = needs.map((n) => n.item);
    const firstThree = items.slice(0, 3).join("، ");
    if (items.length > 3) {
      const extraCount = toArabicDigits(items.length - 3);
      return `إنت جنب السوبرماركت، ومحتاجين: ${firstThree} و${extraCount} كمان.`;
    }
    return `إنت جنب السوبرماركت، ومحتاجين: ${firstThree}.`;
  }

  return null;
}
