// calmGate.ts — الهدوء افتراضي: الإشعار يطلع دلوقتي، ولا يستنى الملخص، ولا يتشال.
export type CalmInput = {
  priority: "critical" | "high" | "normal" | "low";
  quiet: boolean;
  sentToday: number;
  dailyCap: number;
  sameTopicLast6h: boolean;
};

export type CalmDecision = "now" | "digest" | "drop";

export function calmGate(i: CalmInput): CalmDecision {
  const cap = (Number.isFinite(i.dailyCap) && i.dailyCap >= 0) ? i.dailyCap : 0;
  // رقم مش مفهوم يتعامل كأن الحد اتعدّى (الأهدى).
  const sent = Number.isFinite(i.sentToday) ? i.sentToday : cap + 1;

  if (i.priority === "critical") return "now";
  if (i.sameTopicLast6h) return "drop";

  if (i.quiet) {
    if (i.priority === "high" || i.priority === "normal") return "digest";
    return "drop";
  }

  if (sent >= cap) {
    if (i.priority === "high") return sent < cap + 1 ? "now" : "digest";
    if (i.priority === "normal") return "digest";
    return "drop";
  }

  if (i.priority === "low") return "digest";
  return "now";
}
