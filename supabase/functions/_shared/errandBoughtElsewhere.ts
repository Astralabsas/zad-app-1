function norm(s: string): string {
  return s.normalize("NFKC").replace(/[\u064B-\u0652\u0640]/g, "").replace(
    /[أإآ]/g,
    "ا",
  ).replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/^ال/, "").trim().replace(
    /\s+/g,
    " ",
  );
}

export function errandsBoughtElsewhere(
  open: { id: string; item: string; runner: string; createdAt: string }[],
  purchases: { item: string; buyer: string; at: string }[],
): string[] {
  const result: string[] = [];
  const seenIds = new Set<string>();

  for (const errand of open) {
    const nErrandItem = norm(errand.item);
    if (!nErrandItem) continue;

    const errandDate = new Date(errand.createdAt).getTime();

    for (const purchase of purchases) {
      if (purchase.buyer === errand.runner) continue;
      if (new Date(purchase.at).getTime() < errandDate) continue;

      const nPurchaseItem = norm(purchase.item);
      if (!nPurchaseItem) continue;

      const isMatch = nPurchaseItem === nErrandItem ||
        nPurchaseItem.startsWith(nErrandItem + " ") ||
        nErrandItem.startsWith(nPurchaseItem + " ");

      if (isMatch) {
        if (!seenIds.has(errand.id)) {
          result.push(errand.id);
          seenIds.add(errand.id);
        }
        break;
      }
    }
  }

  return result;
}
