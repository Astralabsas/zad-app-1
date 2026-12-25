// بند ٣٤: منتجات SHEIN لكل عميل. الإشارات ⇒ كلمات، النتايج ⇒ صفحات منتج حقيقية، الصورة من الصفحة، السعر لو اتقرا بس،
// ولينك العميل هو لينك اللوحة؛ لينك المنتج تجربة مقفولة.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { parseAffinity } from "../_shared/dealRelevance.ts";
import { sheinPickLink, withProductLinks } from "./chatDeals.ts";
import {
  discoverSheinRows, parseSheinHits, productImage, profileTerms, refreshSheinPicks, rotateDaily, type SheinSignals, sheinCategory, sheinPriceIn, sheinPicksResponse,
  sheinQueries, sheinTitle,
} from "./sheinPicks.ts";

const none: SheinSignals = { shopping: [], needed: [], liked: [], season: [], trending: [], affinities: [] };
const PAGE = "https://m.shein.com/us/Floral-Dress-p-12345-cat-1727.html";
const ONE = "https://onelink.shein.com/60/67x9gydalfpz";

Deno.test("signals become search words in priority order, groceries and the disliked never", () => {
  const dislikes = parseAffinity([{ note: "مش بيحب: ستاير", evidence_count: 3 }]);
  const q = sheinQueries({
    ...none,
    shopping: ["ستاير غرفة", "لبن", "مفارش سرير"],
    needed: ["رز", "علب حفظ مطبخ"],
    liked: ["فستان"],
    trending: ["منظم أدراج"],
    affinities: dislikes,
  });
  assertEquals(q.map((x) => [x.signal, x.term]), [["shopping", "مفارش سرير"], ["needed", "علب حفظ مطبخ"], ["liked", "فستان"]]);
});

Deno.test("no signal that SHEIN could answer means no search at all", () => {
  assertEquals(sheinQueries({ ...none, shopping: ["لبن", "رز", "بيض"], needed: ["زيت"] }), []);
  assertEquals(sheinQueries(none), []);
});

Deno.test("search results: product pages on shein.com only, a clean title, a price only when it was read", () => {
  const found = parseSheinHits([
    { title: "Floral Dress | SHEIN USA", url: `${PAGE}?utm=1`, snippet: "فستان بسعر 129.50 ريال" },
    { title: "SHEIN", url: "https://ar.shein.com/women-p-9-cat-1.html" },
    { title: "Search results | SHEIN", url: "https://www.shein.com/pdsearch/dress/" },
    { title: "Dress", url: "https://evil.example/x-p-1.html" },
    { title: "Same dress again", url: PAGE },
    { title: "بلوزة قطن", url: "https://ar.shein.com/Cotton-Top-p-777.html", snippet: "من غير سعر" },
  ]);
  assertEquals(found, [
    { pageUrl: PAGE, title: "Floral Dress", price: 129.5, currency: "SAR" },
    { pageUrl: "https://ar.shein.com/Cotton-Top-p-777.html", title: "بلوزة قطن", price: null, currency: null },
  ]);
});

Deno.test("titles and prices", () => {
  assertEquals(sheinTitle("Women Floral Dress - SHEIN EG"), "Women Floral Dress");
  assertEquals(sheinTitle("Wide-Leg Pants"), "Wide-Leg Pants");
  assertEquals(sheinTitle("شي ان"), null);
  assertEquals(sheinPriceIn("السعر ١٢٠ جنيه"), { price: 120, currency: "EGP" });
  assertEquals(sheinPriceIn("AED 45.5"), { price: 45.5, currency: "AED" });
  assertEquals(sheinPriceIn("خصم 50% على كل شيء"), null);
  assertEquals(productImage("https://img.ltwebstatic.com/images3_pi/a.jpg"), "https://img.ltwebstatic.com/images3_pi/a.jpg");
  assertEquals(productImage("https://img.ltwebstatic.com/shein-logo.png"), null);
  assertEquals(sheinCategory("مكياج"), "beauty");
  assertEquals(sheinCategory("ستاير"), "fashion_home");
});

const now = Date.parse("2026-12-06T10:00:00Z");

Deno.test("discovery: the page's own image, one pick per page, a failing search or picture is skipped", async () => {
  const rows = await discoverSheinRows("u1", "SA", [{ term: "فستان", signal: "liked" }, { term: "ستاير", signal: "shopping" }], {
    now: () => now,
    search: (query) => {
      if (query.startsWith("ستاير")) return Promise.reject(new Error("down"));
      return Promise.resolve([{ title: "Floral Dress | SHEIN", url: PAGE, snippet: "" }]);
    },
    preview: () => Promise.reject(new Error("blocked")),
  });
  assertEquals(rows.length, 1);
  assertEquals(rows[0].image_url, null);
  assertEquals([rows[0].page_url, rows[0].signal, rows[0].category], [PAGE, "liked", "fashion_home"]);
  assertEquals(rows[0].expires_at, "2026-12-13T10:00:00.000Z");
  const withImage = await discoverSheinRows("u1", "SA", [{ term: "فستان", signal: "liked" }], {
    now: () => now,
    search: () => Promise.resolve([{ title: "Floral Dress | SHEIN", url: PAGE }]),
    preview: (url) => Promise.resolve(url === PAGE ? "https://img.ltwebstatic.com/a.jpg" : null),
  });
  assertEquals(withImage[0].image_url, "https://img.ltwebstatic.com/a.jpg");
  const withFallback = await discoverSheinRows("u1", "SA", [{ term: "فستان", signal: "liked" }], {
    now: () => now,
    search: () => Promise.resolve([{ title: "Floral Dress | SHEIN", url: PAGE }]),
    preview: () => Promise.resolve(null),
    fallbackImage: () => Promise.resolve("https://images.unsplash.com/photo-1"),
  });
  assertEquals(withFallback[0].image_url, "https://images.unsplash.com/photo-1");
});

// ── refresh: the gates, with a fake database ────────────────────────────────────────────────────────
function fakeDb(o: { country?: string | null; minor?: boolean | null; offers?: number; last?: string | null; rate?: boolean; shopping?: string[] }) {
  const writes: Array<{ table: string; op: string; rows?: unknown }> = [];
  const chain = (table: string, result: () => unknown) => {
    const c: any = {};
    for (const m of ["select", "eq", "or", "in", "order", "limit", "lt", "is", "contains"]) c[m] = () => c;
    c.maybeSingle = () => Promise.resolve({ data: result() });
    c.then = (res: (v: unknown) => unknown) => Promise.resolve({ data: result(), error: null }).then(res);
    c.upsert = (rows: unknown) => { writes.push({ table, op: "upsert", rows }); return Promise.resolve({ error: null }); };
    c.delete = () => { writes.push({ table, op: "delete" }); return c; };
    return c;
  };
  const sb: any = {
    from: (table: string) => chain(table, () => {
      switch (table) {
        case "zad_users": return { country: o.country ?? "SA" };
        case "zad_affiliate_offers": return o.offers === 0 ? [] : [{ id: "o1" }];
        case "zad_shein_member_picks": return o.last ? { found_at: o.last } : null;
        case "zad_shopping_list": return (o.shopping ?? ["ستاير غرفة"]).map((item_name) => ({ item_name }));
        case "family_members": return null;
        default: return table === "zad_shein_products" ? [] : null;
      }
    }),
    rpc: (fn: string) => Promise.resolve(
      fn === "zad_is_minor_user" ? { data: "minor" in o ? o.minor : false, error: null }
        : fn === "zad_rate_take" ? { data: { ok: o.rate ?? true }, error: null } : { data: null, error: null },
    ),
  };
  return { sb, writes };
}

const deps = (calls: string[]) => ({
  now: () => now,
  search: (q: string) => { calls.push(q); return Promise.resolve([{ title: "Curtain | SHEIN", url: "https://ar.shein.com/Curtain-p-55.html" }]); },
  preview: () => Promise.resolve("https://img.ltwebstatic.com/c.jpg"),
});

Deno.test("refresh: a customer with signals gets saved picks", async () => {
  const calls: string[] = [];
  const { sb, writes } = fakeDb({});
  const r = await refreshSheinPicks(sb, "u1", deps(calls));
  assertEquals(r, { ok: true, refreshed: true, count: 5 }); // one product, then four ideas from the profile
  assertEquals(calls.length, 3); // the list's own word, then two from the profile
  assert(calls[0].startsWith("ستاير") && calls[0].includes("site:shein.com"));
  const up = writes.find((w) => w.op === "upsert")!;
  assertEquals((up.rows as Array<{ user_id: string; signal: string }>)[0].user_id, "u1");
});

Deno.test("refresh: Turkey, a child, an unknown age, no dashboard link, a fresh list, the daily cap or no signals: no search", async () => {
  const cases: Array<[string, Parameters<typeof fakeDb>[0]]> = [
    ["tr", { country: "TR" }],
    ["minor", { minor: true }],
    ["minor", { minor: null }],
    ["no_link", { offers: 0 }],
    ["fresh", { last: new Date(now - 3_600_000).toISOString() }],
    ["rate", { rate: false }],
  ];
  for (const [why, o] of cases) {
    const calls: string[] = [];
    const { sb, writes } = fakeDb(o);
    assertEquals(await refreshSheinPicks(sb, "u1", deps(calls)), { ok: true, refreshed: false, skipped: why }, why);
    assertEquals(calls, [], why);
    assertEquals(writes, [], why);
  }
});

Deno.test("refresh: an old list is refreshed again", async () => {
  const { sb } = fakeDb({ last: new Date(now - 25 * 3_600_000).toISOString() });
  assertEquals((await refreshSheinPicks(sb, "u1", deps([]))).refreshed, true);
});

// ── links: the dashboard link is the default and the guarantee ─────────────────────────────────────────
const item = { id: "1", title: "t", reason: "needed", web_url: ONE, app_url: ONE, page_url: PAGE };
const on = (k: string) => ({ ZAD_SHEIN_PRODUCT_PARAMS: "1", SHEIN_AFFILIATE_ID: "1234567890" })[k];

Deno.test("links, mode off: the dashboard link, and the product page never leaves the server", () => {
  const [out] = withProductLinks([item], () => undefined);
  assertEquals(out, { id: "1", title: "t", reason: "needed", web_url: ONE, app_url: ONE, section: true });
  // the catalog's own item has its own link: not a section
  assertEquals("section" in withProductLinks([{ ...item, page_url: null }], () => undefined)[0], false);
  assert(!JSON.stringify(out).includes("page_url") && !JSON.stringify(out).includes("-p-12345"));
});

Deno.test("links, mode on: member picks open their own page with the three parameters; the catalog keeps the dashboard link", () => {
  const catalog = { ...item, id: "2", page_url: null };
  const [mine, other] = withProductLinks([item, catalog], on);
  const want = `${PAGE}?ad_type=KOC&campaign=goods&koc_id=1234567890`;
  assertEquals([mine.web_url, mine.app_url], [want, want]);
  assertEquals([other.web_url, other.app_url], [ONE, ONE]);
  assertEquals(sheinPickLink({ title: "t", price: null, currency: null, reason: "needed", web_url: want, app_url: want }), want);
  // a product page without the parameters is still not a link
  assertEquals(sheinPickLink({ title: "t", price: null, currency: null, reason: "needed", web_url: PAGE, app_url: null }), null);
});

Deno.test("links, mode on without an id: back to the dashboard link", () => {
  const [out] = withProductLinks([item], (k) => k === "ZAD_SHEIN_PRODUCT_PARAMS" ? "1" : undefined);
  assertEquals(out.web_url, ONE);
});

Deno.test("the app's answer: items without the page, due when the list is old, refresh on request", async () => {
  const calls: string[] = [];
  const db = fakeDb({});
  const sb = db.sb;
  const inner = sb.rpc;
  sb.rpc = (fn: string, args: unknown) => fn === "zad_shein_picks_for"
    ? Promise.resolve({ data: { ok: true, items: [item] }, error: null })
    : inner(fn, args);
  const read = await sheinPicksResponse(sb, "u1", { refresh: false }, deps(calls), () => undefined);
  assertEquals(read, { ok: true, items: [{ id: "1", title: "t", reason: "needed", web_url: ONE, app_url: ONE, section: true }], due: true, refreshed: false });
  assertEquals(calls, []);
  const refreshed = await sheinPicksResponse(sb, "u1", { refresh: true }, deps(calls), () => undefined);
  assertEquals([refreshed.refreshed, refreshed.due], [true, false]);
  sb.rpc = () => Promise.resolve({ data: null, error: { message: "x" } });
  assertEquals(await sheinPicksResponse(sb, "u1", { refresh: false }, deps([])), { ok: false });
});

Deno.test("a grocery-only home still gets its own searches: from the profile, different tomorrow, never a disliked thing", () => {
  const woman = profileTerms({ gender: "female", role: "mother" }, "SA");
  assert(woman.includes("عباية") && woman.includes("ملابس أطفال"));
  const man = profileTerms({ gender: "male" }, "EG");
  assert(man.includes("قميص رجالي") && !man.includes("فستان"));
  assert(!profileTerms({}, "EG").includes("فستان"));
  // every profile word is something SHEIN sells, or sheinQueries would silently drop it
  for (const term of [...woman, ...man]) assertEquals(sheinQueries({ ...none, trending: [term] }).length, 1, term);
  const today = sheinQueries({ ...none, shopping: ["لبن"], trending: rotateDaily(man, "u1", now) });
  const tomorrow = sheinQueries({ ...none, shopping: ["لبن"], trending: rotateDaily(man, "u1", now + 86_400_000) });
  assertEquals([today.length, tomorrow.length], [2, 2]);
  assert(today.every((q) => !tomorrow.some((t) => t.term === q.term)), JSON.stringify([today, tomorrow]));
  const dislikes = parseAffinity([{ note: "مش بيحب: ستاير", evidence_count: 3 }]);
  assertEquals(sheinQueries({ ...none, trending: ["ستاير"], affinities: dislikes }), []);
});

Deno.test("refresh: search finds no product page, the customer still gets a list of their own", async () => {
  const run = async (shopping: string[]) => {
    const { sb, writes } = fakeDb({ shopping });
    const r = await refreshSheinPicks(sb, "u1", {
      now: () => now,
      search: () => Promise.resolve([{ title: "Bedding | SHEIN", url: "https://ar.shein.com/pdsearch/bedding/" }]),
      preview: () => Promise.reject(new Error("an idea has no product page to read")),
      fallbackImage: () => Promise.resolve("https://images.unsplash.com/photo-1"),
    });
    assertEquals(r.refreshed, true);
    return writes.find((w) => w.op === "upsert")!.rows as Array<Record<string, unknown>>;
  };
  const one = await run(["مفارش سرير", "لبن"]);
  const two = await run(["ستاير غرفة"]);
  assertEquals([one[0].title, one[0].signal, two[0].title], ["مفارش سرير", "shopping", "ستاير غرفة"]);
  for (const r of [...one, ...two]) {
    assertEquals([r.price, r.image_url], [null, "https://images.unsplash.com/photo-1"]);
    assert(/^https:\/\/([a-z0-9-]+\.)*shein\.com\//.test(String(r.page_url)) && String(r.page_url).length <= 500); // the table's own check
  }
  assertEquals(new Set(one.map((r) => r.page_url)).size, one.length);
  assert(one.length <= 8 && !one.some((r) => r.title === "لبن"));
});
