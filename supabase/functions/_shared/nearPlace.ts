export type PlaceKind = "pharmacy" | "supermarket" | "home" | "work" | "school";
export type Med = { name: string; owner: string | null; daysLeft: number };
export type Need = { item: string };

const COOLDOWN_MS = 6 * 60 * 60 * 1000;

function toArabicIndic(num: number): string {
  const digits = "٠١٢٣٤٥٦٧٨٩";
  return String(Math.max(0, Math.floor(num)))
    .split("")
    .map((d) => digits[parseInt(d, 10)] ?? d)
    .join("");
}

/**
 * 4.8: Privacy-safe proximity nudge when the user is near a pharmacy or supermarket.
 * Enforces a 6-hour cooldown and stays silent at home/work/school.
 */
export function nearPlace(
  kind: PlaceKind,
  meds: readonly Med[],
  needs: readonly Need[],
  lastNudgeAt: string | null,
  now: string,
): string | null {
  if (lastNudgeAt !== null) {
    const lastTime = new Date(lastNudgeAt).getTime();
    const nowTime = new Date(now).getTime();
    if (Number.isFinite(lastTime) && Number.isFinite(nowTime)) {
      const diffMs = nowTime - lastTime;
      if (diffMs >= 0 && diffMs < COOLDOWN_MS) {
        return null;
      }
    }
  }

  if (kind === "pharmacy") {
    const relevantMeds = meds
      .map((m) => ({
        name: String(m.name ?? "").trim(),
        owner: m.owner ? String(m.owner).trim() || null : null,
        daysLeft: Number.isFinite(m.daysLeft) ? Math.max(0, Math.floor(m.daysLeft)) : Infinity,
      }))
      .filter((m) => m.name !== "" && m.daysLeft <= 3);

    if (relevantMeds.length === 0) {
      return null;
    }

    const sorted = [...relevantMeds].sort((a, b) => {
      if (a.daysLeft !== b.daysLeft) return a.daysLeft - b.daysLeft;
      return a.name.localeCompare(b.name);
    });

    const first = sorted[0];
    let firstSentence: string;

    if (first.daysLeft === 0) {
      if (first.owner) {
        firstSentence = `إنت جنب الصيدلية، ودوا ${first.owner} (${first.name}) خلص النهارده.`;
      } else {
        firstSentence = `إنت جنب الصيدلية، و${first.name} خلص النهارده.`;
      }
    } else {
      const d = toArabicIndic(first.daysLeft);
      if (first.owner) {
        firstSentence = `إنت جنب الصيدلية، ودوا ${first.owner} (${first.name}) فاضله ${d} يوم.`;
      } else {
        firstSentence = `إنت جنب الصيدلية، و${first.name} فاضله ${d} يوم.`;
      }
    }

    if (sorted.length > 1) {
      const k = toArabicIndic(sorted.length - 1);
      return `${firstSentence} و${k} أدوية تانية قربت تخلص.`;
    }

    return firstSentence;
  }

  if (kind === "supermarket") {
    const items = needs.map((n) => String(n.item ?? "").trim()).filter((s) => s !== "");
    if (items.length === 0) {
      return null;
    }

    const shown = items.slice(0, 3);
    const joined = shown.join("، ");
    const moreCount = items.length - 3;

    let suffix = "";
    if (moreCount > 0) {
      const n = toArabicIndic(moreCount);
      suffix = ` و${n} كمان`;
    }

    return `إنت جنب السوبرماركت، ومحتاجين: ${joined}${suffix}.`;
  }

  // home, work, school
  return null;
}
