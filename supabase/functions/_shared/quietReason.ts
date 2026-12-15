export type Send = {
  at: string;
  title: string | null;
  held: boolean;
  critical: boolean;
  priority: "low" | "normal" | "high";
};

export function quietReason(
  sends: Send[],
  topic: string,
  cap: number,
): string {
  const trimmedTopic = topic.trim();
  const lowerTopic = trimmedTopic.toLowerCase();

  if (!lowerTopic) {
    return `لم أجد شيء عن «${trimmedTopic}» أُرسلت أو أُجّلت اليوم.`;
  }

  const matches = sends.filter(
    (s) => s.title !== null && s.title.toLowerCase().includes(lowerTopic),
  );

  if (matches.length === 0) {
    return `لم أجد شيء عن «${trimmedTopic}» أُرسلت أو أُجّلت اليوم.`;
  }

  matches.sort(
    (a, b) => new Date(b.at).getTime() - new Date(a.at).getTime(),
  );

  const latest = matches[0];

  const date = new Date(latest.at);
  const hh = String(date.getUTCHours()).padStart(2, "0");
  const mm = String(date.getUTCMinutes()).padStart(2, "0");
  const timeStr = toArabicDigits(`${hh}:${mm}`);

  if (latest.critical) {
    return `أُرسلت فوراً الساعة ${timeStr} لأنها مهمة.`;
  }

  if (latest.held) {
    const capStr = toArabicDigits(cap);
    return `أُجّلت لأننا وصلنا حد ${capStr} رسالة في اليوم، وستجدها في ملخص المساء.`;
  }

  return `أُرسلت الساعة ${timeStr}.`;
}

function toArabicDigits(val: string | number): string {
  return String(val).replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
}
