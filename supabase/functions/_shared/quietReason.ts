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
    return `مالقيتش حاجة عن «${trimmedTopic}» اتبعتت أو اتأجلت النهارده.`;
  }

  const matches = sends.filter(
    (s) => s.title !== null && s.title.toLowerCase().includes(lowerTopic),
  );

  if (matches.length === 0) {
    return `مالقيتش حاجة عن «${trimmedTopic}» اتبعتت أو اتأجلت النهارده.`;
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
    return `اتبعتت فوراً الساعة ${timeStr} لأنها مهمة.`;
  }

  if (latest.held) {
    const capStr = toArabicDigits(cap);
    return `اتأجلت عشان وصلنا حد ${capStr} رسايل في اليوم، وهتلاقيها في ملخص المسا.`;
  }

  return `اتبعتت الساعة ${timeStr}.`;
}

function toArabicDigits(val: string | number): string {
  return String(val).replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
}
