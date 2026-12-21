export type ExpiryStep =
  | { kind: "keep" }
  | { kind: "nudge" }
  | { kind: "expire"; senderText: string };

export function expiryStep(
  e: {
    status: string;
    createdIso: string;
    nudgedIso?: string | null;
    urgent: boolean;
    toAlias: string | null;
  },
  nowIso: string,
): ExpiryStep {
  if (e.status !== "pending" && e.status !== "delivered") {
    return { kind: "keep" };
  }

  const createdMs = Date.parse(e.createdIso);
  const nowMs = Date.parse(nowIso);
  if (Number.isNaN(createdMs) || Number.isNaN(nowMs)) {
    return { kind: "keep" };
  }

  const h = (nowMs - createdMs) / (1000 * 60 * 60);

  const nudgeThreshold = e.urgent ? 1 : 12;
  const expireThreshold = e.urgent ? 3 : 24;

  if (h >= expireThreshold) {
    const alias = e.toAlias ?? "محدش";
    return {
      kind: "expire",
      senderText: `${alias} مارّدش على الطلب. تحب تبعته لحد تاني؟`,
    };
  }

  if (h >= nudgeThreshold && !e.nudgedIso) {
    return { kind: "nudge" };
  }

  return { kind: "keep" };
}
