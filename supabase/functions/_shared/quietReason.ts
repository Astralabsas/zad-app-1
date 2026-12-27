export type Send = {
  at: string;
  title: string | null;
  held: boolean;
  critical: boolean;
  priority: "low" | "normal" | "high";
};

function toArabicDigits(strOrNum: string | number): string {
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(strOrNum).replace(/\d/g, (d) => arabicDigits[Number(d)]);
}

function formatUtcTime(isoStr: string): string {
  const date = new Date(isoStr);
  const hours = String(date.getUTCHours()).padStart(2, "0");
  const minutes = String(date.getUTCMinutes()).padStart(2, "0");
  return toArabicDigits(`${hours}:${minutes}`);
}

export function quietReason(sends: Send[], topic: string, cap: number): string {
  const trimmedTopic = topic.trim();
  if (!trimmedTopic) {
    return `مالقيتش حاجة عن «${trimmedTopic}» اتبعتت أو اتأجلت النهارده.`;
  }

  const lowerTopic = trimmedTopic.toLowerCase();
  const matching = sends.filter(
    (s) => s.title !== null && s.title.toLowerCase().includes(lowerTopic)
  );

  if (matching.length === 0) {
    return `مالقيتش حاجة عن «${trimmedTopic}» اتبعتت أو اتأجلت النهارده.`;
  }

  matching.sort((a, b) => new Date(b.at).getTime() - new Date(a.at).getTime());
  const latest = matching[0];

  if (latest.critical) {
    return `اتبعتت فوراً الساعة ${formatUtcTime(latest.at)} لأنها مهمة.`;
  }

  if (latest.held) {
    return `اتأجلت عشان وصلنا حد ${toArabicDigits(cap)} رسايل في اليوم، وهتلاقيها في ملخص المسا.`;
  }

  return `اتبعتت الساعة ${formatUtcTime(latest.at)}.`;
}
