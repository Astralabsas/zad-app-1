export type Dialect = "eg" | "sa";

export function errandNotice(
  e: {
    status: string;
    runner: string | null;
    item: string | null;
    alt?: string | null;
    reroutedTo?: string | null;
  },
  d: Dialect,
): string | null {
  const runner = e.runner ?? "فرد من العيلة";
  const item = e.item ?? "الطلب";

  switch (e.status) {
    case "accepted":
      return d === "eg"
        ? `${runner} هيجيب ${item}`
        : `${runner} بيجيب ${item}`;
    case "declined":
      if (e.reroutedTo) {
        return d === "eg"
          ? `${runner} مش هيقدر، فبعتّها لـ${e.reroutedTo}`
          : `${runner} ما يقدر، أرسلتها لـ${e.reroutedTo}`;
      }
      return d === "eg"
        ? `${runner} مش هيقدر. تحب تطلبها من حد تاني؟`
        : `${runner} ما يقدر. تبي تطلبها من أحد ثاني؟`;
    case "expired":
      if (e.reroutedTo) {
        return d === "eg"
          ? `${runner} مارّدش، فبعتّها لـ${e.reroutedTo}`
          : `${runner} ما رد، أرسلتها لـ${e.reroutedTo}`;
      }
      return d === "eg"
        ? `${runner} مارّدش. تحب تطلبها من حد تاني؟`
        : `${runner} ما رد. تبي تطلبها من أحد ثاني؟`;
    case "alt_proposed":
      if (e.alt == null) return null;
      return d === "eg"
        ? `${item} مش موجود، ${runner} لقى ${e.alt}. ينفع؟`
        : `${item} مو موجود، ${runner} لقى ${e.alt}. يمشي؟`;
    case "unavailable":
      return d === "eg"
        ? `${item} مش موجود دلوقتي`
        : `${item} مو موجود الحين`;
    case "done":
      return `${runner} جاب ${item}`;
    default:
      return null;
  }
}
