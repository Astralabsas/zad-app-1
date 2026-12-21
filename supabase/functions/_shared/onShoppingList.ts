function norm(s: string): string {
  return s
    .normalize("NFKC")
    .replace(/[\u064B-\u0652\u0640]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .split(/\s+/)
    .map((w) => w.replace(/^ال/, ""))
    .join(" ")
    .trim();
}

export function onShoppingList(
  requestText: string,
  pending: string[],
): string | null {
  const normRequest = ` ${norm(requestText)} `;
  for (const item of pending) {
    const normItem = norm(item);
    if (normItem.length < 2) continue;
    if (normRequest.includes(` ${normItem} `)) {
      return item;
    }
  }
  return null;
}
