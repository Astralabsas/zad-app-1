import { assertEquals, assert } from "jsr:@std/assert@1";
import { handle, namedOnPage, pageNumbers } from "./scout.ts";

const SECRET = "s3cret-value";
Deno.env.set("ZAD_SCOUT_SECRET", SECRET);

const SEEDS = [{ country: "EG", store: "Carrefour", currency: "EGP" }];
const GOOD = "https://www.carrefouregypt.com/mafegypt/ar/p/milk";
const NOW = Date.parse("2026-12-20T10:00:00Z");

function fakeSb(opts: { rpcResult?: unknown; rpcError?: boolean; targets?: unknown[] } = {}) {
  const calls: Array<{ fn: string; args: unknown }> = [];
  let reads = 0;
  const sb = {
    from() {
      reads++;
      return { select: () => ({ eq: () => Promise.resolve({ data: SEEDS, error: null }) }) };
    },
    rpc(fn: string, args: unknown) {
      calls.push({ fn, args });
      if (fn === "zad_deal_search_targets") return Promise.resolve({ data: opts.targets ?? [], error: null });
      if (opts.rpcError) return Promise.resolve({ data: null, error: { message: "boom" } });
      return Promise.resolve({ data: opts.rpcResult ?? { ok: true, id: "x" }, error: null });
    },
  };
  return { sb: sb as never, calls, reads: () => reads };
}

type Fetch = (url: string, init?: RequestInit) => Promise<Response>;
const page = (body: string, status = 200) => () => Promise.resolve(new Response(body, { status }));

function deps(sb: unknown, fetcher: Fetch = page("<p>Milk 12.50 EGP, was 15</p>"), flag = "1") {
  return {
    env: (n: string) => (n === "ZAD_MUSE_SCOUT" ? flag : undefined),
    sb: sb as never,
    fetcher: fetcher as typeof fetch,
    now: () => NOW,
  };
}

const rpc = (method: string, params: unknown, token: string | null = SECRET) =>
  new Request("https://x/zad-scout", {
    method: "POST",
    headers: token ? { authorization: `Bearer ${token}`, "content-type": "application/json" } : {},
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }),
  });

const offer = (o: Record<string, unknown> = {}) => ({
  country: "EG", store: "Carrefour", item_name: "Milk 1L", price: 12.5, currency: "EGP", source_url: GOOD, ...o,
});

async function submit(offers: unknown[], d = deps(fakeSb().sb)) {
  const res = await handle(rpc("tools/call", { name: "submit_offers", arguments: { offers } }), d);
  const body = await res.json();
  return JSON.parse(body.result.content[0].text).results as Array<{ item_name?: unknown; accepted: boolean; reason?: string }>;
}

Deno.test("flag off: 404 and nothing is read", async () => {
  const f = fakeSb();
  const res = await handle(rpc("tools/list", {}), deps(f.sb, undefined, "0"));
  assertEquals(res.status, 404);
  assertEquals(f.reads() + f.calls.length, 0);
});

Deno.test("wrong or missing secret is 401", async () => {
  const f = fakeSb();
  assertEquals((await handle(rpc("tools/list", {}, "nope"), deps(f.sb))).status, 401);
  assertEquals((await handle(rpc("tools/list", {}, null), deps(f.sb))).status, 401);
  assertEquals((await handle(rpc("tools/list", {}), deps(f.sb))).status, 200);
});

Deno.test("tasks carry only country, city, store, currency", async () => {
  const f = fakeSb({
    targets: [
      { country: "EG", store: "Carrefour", currency: "EGP", city: "Cairo", homes: 9, seen: 3, user_id: "u1" },
      { country: "EG", store: "Some Home's Corner Shop", currency: "EGP", city: "Giza", homes: 3, seen: 1 },
    ],
  });
  const res = await handle(rpc("tools/call", { name: "get_research_tasks", arguments: {} }), deps(f.sb));
  const out = JSON.parse((await res.json()).result.content[0].text);
  assertEquals(out.tasks, [{ country: "EG", city: "Cairo", store: "Carrefour", currency: "EGP" }]);
  assertEquals(Object.keys(out).sort(), ["instruction", "tasks"]);
  assert(out.instruction.includes("Official store pages only"));
});

Deno.test("a good offer is accepted and written as scout", async () => {
  const f = fakeSb();
  const r = await submit([offer({ price_before: 15 })], deps(f.sb));
  assertEquals(r[0].accepted, true);
  const put = f.calls.find((c) => c.fn === "zad_deal_put")!.args as { p: Record<string, unknown> };
  assertEquals(put.p.source_kind, "scout");
  assertEquals(put.p.deal_kind, "discount");
});

Deno.test("each refusal reason", async () => {
  const cases: Array<[unknown, string]> = [
    [offer({ item_name: "x" }), "bad_shape"],
    [offer({ source_url: undefined }), "bad_shape"],
    [offer({ valid_until: "not a date" }), "bad_shape"],
    [offer({ price: 0 }), "bad_price"],
    [offer({ price: "12" }), "bad_price"],
    [offer({ price_before: 12.5 }), "bad_price_before"],
    [offer({ store: "Other" }), "store_not_allowed"],
    [offer({ currency: "SAR" }), "store_not_allowed"],
    [offer({ country: "SA" }), "store_not_allowed"],
    [offer({ source_url: "https://evil.example.com/p" }), "untrusted_url"],
    [offer({ source_url: "https://www.amazon.eg/dp/B0" }), "amazon_not_allowed"],
    [offer({ item_name: "Milk 2019 pack" }), "stale_or_untrusted"],
    [offer({ valid_until: "2026-12-01" }), "stale_or_untrusted"],
    [offer({ price: 99 }), "price_not_on_page"],
    [offer({ price_before: 40 }), "price_before_not_on_page"],
    [offer({ item_name: "Olive oil" }), "item_not_on_page"],
    [offer({ item_name: "Milk chocolate" }), "item_not_on_page"],
    [offer({ source_url: "https://www.noon.com/egypt-ar/milk" }), "store_not_on_page"],
  ];
  for (const [o, reason] of cases) {
    const f = fakeSb();
    const r = await submit([o], deps(f.sb));
    assertEquals(r[0], { item_name: (o as { item_name?: unknown }).item_name, accepted: false, reason }, JSON.stringify(o));
    assertEquals(f.calls.filter((c) => c.fn === "zad_deal_put").length, 0);
  }
});

Deno.test("page status other than 200 is refused", async () => {
  const r = await submit([offer()], deps(fakeSb().sb, page("<p>12.50</p>", 404)));
  assertEquals(r[0].reason, "page_status_404");
});

Deno.test("made-up valid_until on an untrusted host is refused", async () => {
  const f = fakeSb();
  const r = await submit([offer({ source_url: "https://evil.example.com/p", valid_until: "2026-12-30" })], deps(f.sb));
  assertEquals(r[0].reason, "untrusted_url");
  assertEquals(f.calls.length, 0);
});

Deno.test("redirect to an untrusted host is refused, a trusted one is followed", async () => {
  const f1 = fakeSb();
  const away: Fetch = () => Promise.resolve(new Response(null, { status: 302, headers: { location: "https://evil.example.com/x" } }));
  assertEquals((await submit([offer()], deps(f1.sb, away)))[0].reason, "redirect_to_untrusted_host");
  assertEquals(f1.calls.length, 0);

  let n = 0;
  const hop: Fetch = () =>
    Promise.resolve(++n === 1
      ? new Response(null, { status: 301, headers: { location: "/mafegypt/ar/p/milk2" } })
      : new Response("<b>Milk 12.50</b>"));
  assertEquals((await submit([offer()], deps(fakeSb().sb, hop)))[0].accepted, true);

  const loop: Fetch = () => Promise.resolve(new Response(null, { status: 302, headers: { location: GOOD } }));
  assertEquals((await submit([offer()], deps(fakeSb().sb, loop)))[0].reason, "too_many_redirects");
});

Deno.test("price must be a whole token: 12 vs 120 vs 12.95", async () => {
  const body = (s: string) => deps(fakeSb().sb, page(`<p>${s}</p>`));
  assertEquals((await submit([offer({ price: 12 })], body("Milk 120 EGP")))[0].reason, "price_not_on_page");
  assertEquals((await submit([offer({ price: 12 })], body("Milk 12.95 EGP")))[0].reason, "price_not_on_page");
  assertEquals((await submit([offer({ price: 12 })], body("Milk 112 EGP")))[0].reason, "price_not_on_page");
  assertEquals((await submit([offer({ price: 12 })], body("Milk 12 EGP")))[0].accepted, true);
  assertEquals((await submit([offer({ price: 12.5 })], body("Milk 12.50")))[0].accepted, true);
  assertEquals((await submit([offer({ price: 12 })], body("Milk 12.00")))[0].accepted, true);
});

Deno.test("Arabic digits and thousands separators", () => {
  assertEquals(pageNumbers("السعر ١٢٫٥٠ ج"), [12.5]);
  assertEquals(pageNumbers("السعر ١٢ جنيه"), [12]);
  assertEquals(pageNumbers("1,299.50 and 12,5"), [1299.5, 12.5]);
  assertEquals(pageNumbers("<script>var a=77</script><div class=\"p88\">5</div>"), [5]);
});

Deno.test("Arabic-digit price on the page matches", async () => {
  const r = await submit([offer({ price: 12, item_name: "اللبن" })], deps(fakeSb().sb, page("<p>اللبن ١٢ ج</p>")));
  assertEquals(r[0].accepted, true);
});

Deno.test("rpc failure or refusal is not success", async () => {
  const r1 = await submit([offer()], deps(fakeSb({ rpcError: true }).sb));
  assertEquals(r1[0].accepted, false);
  const r2 = await submit([offer()], deps(fakeSb({ rpcResult: { ok: false, reason: "already_over" } }).sb));
  assertEquals(r2[0], { item_name: "Milk 1L", accepted: false, reason: "not_saved:already_over" });
});

Deno.test("0 or more than 20 offers is refused", async () => {
  const f = fakeSb();
  for (const offers of [[], Array(21).fill(offer())]) {
    const res = await handle(rpc("tools/call", { name: "submit_offers", arguments: { offers } }), deps(f.sb));
    assertEquals((await res.json()).result.isError, true);
  }
  assertEquals(f.calls.length, 0);
});

Deno.test("protocol: initialize, notification, unknown tool", async () => {
  const f = fakeSb();
  const init = await (await handle(rpc("initialize", { protocolVersion: "2025-06-18" }), deps(f.sb))).json();
  assertEquals(init.result.protocolVersion, "2025-06-18");
  const note = new Request("https://x", {
    method: "POST", headers: { authorization: `Bearer ${SECRET}` },
    body: JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }),
  });
  assertEquals((await handle(note, deps(f.sb))).status, 202);
  assertEquals((await (await handle(rpc("tools/call", { name: "x" }), deps(f.sb))).json()).error.code, -32602);
});

Deno.test("names match across Arabic spellings, and script text does not count", () => {
  assert(namedOnPage("جبنة", "<h1>جبنه رومي</h1>"));
  assert(!namedOnPage("جبنة", "<script>جبنة</script><p>لبن</p>"));
  assert(!namedOnPage("--", "<p>--</p>"));
});
