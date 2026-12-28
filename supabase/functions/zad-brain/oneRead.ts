// قراية واحدة للفة الشات: نفس الطلب مايروحش للقاعدة مرتين. نسخة جديدة لكل طلب، وأي حاجة غير القراية بتمسح الذاكرة.

// Read-only in their newest migration (all STABLE/IMMUTABLE, as is everything they call). Unsure = not listed.
const READ_RPCS = new Set([
  "zad_market_timezone",
  "zad_is_minor_user",
  "zad_forecast_accuracy",
  "zad_cash_balance",
  "zad_budget_state",
]);

// The headers that change the answer.
const KEY_HEADERS = ["authorization", "accept", "accept-profile", "content-profile", "prefer", "range"];

export function oneReadFetch(base: typeof fetch = fetch): typeof fetch {
  const memory = new Map<string, Promise<Response>>();
  return async (input, init) => {
    const request = input instanceof Request ? input : null;
    const url = request ? request.url : String(input);
    const method = (init?.method ?? request?.method ?? "GET").toUpperCase();
    const body = init?.body ?? "";
    const { pathname } = new URL(url);
    const isRead = !request && typeof body === "string" && pathname.startsWith("/rest/v1/") &&
      (method === "GET" || method === "HEAD" ||
        (method === "POST" && pathname.startsWith("/rest/v1/rpc/") && READ_RPCS.has(pathname.slice("/rest/v1/rpc/".length))));
    if (!isRead) {
      memory.clear();
      try {
        return await base(input, init);
      } finally {
        memory.clear();
      }
    }
    // One caller's abort must not fail the others.
    if (init?.signal) return base(input, init);
    const headers = new Headers(init?.headers);
    const key = JSON.stringify([method, url, body, ...KEY_HEADERS.map((h) => headers.get(h))]);
    let shared = memory.get(key);
    if (!shared) {
      const mine = base(input, init);
      const forget = () => {
        if (memory.get(key) === mine) memory.delete(key);
      };
      memory.set(key, mine);
      mine.then((res) => res.status >= 400 && forget(), forget);
      shared = mine;
    }
    return (await shared).clone();
  };
}
