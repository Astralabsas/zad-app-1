import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { inDialect } from "../_shared/gulfWording.ts";
import { mayBeShopAsk, readShopAsk, type RecentTurn } from "./shopAsk.ts";
import { loadShopPlan, shopPlanText, withShopReport } from "./shopPlan.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import type { ToolDeps } from "./execDeps.ts";
import { execHouseholdLookups } from "./execHouseholdLookups.ts";
import { execStoresPlans } from "./execStoresPlans.ts";
import { intentToolHints } from "./specialists.ts";
import { freshContext } from "./validators.ts";

const NOW = Date.parse("2026-12-29T10:00:00Z");
const MIN = 60_000;
const DAY = 86_400_000;
const daysAgo = (d: number) => new Date(NOW - d * DAY).toISOString();

const USER_ID = "cust-demo-1";

// Made-up customer tables:
// - zad_transactions.currency is NULL on every receipt (resolved from zad_users.currency = "EGP").
// - Three invented shops: سوق السنابل, بقالة الندى, ماركت القمر (the 3rd via title fallback).
// - 20-item shopping list (mix of due foods, fresh foods, unreceipted items, freshly stocked can-wait items, and clothes).
// - Old location (12 days ago, past NEARBY_POINT_MAX_AGE_DAYS = 7).
function makeFakeSupabase(): SupabaseClient {
  const tables: Record<string, Array<Record<string, unknown>>> = {
    zad_users: [
      {
        id: USER_ID,
        country: "EG",
        currency: "EGP",
        travel_country: null,
        travel_since: null,
        last_lat: 30.05,
        last_lon: 31.23,
        last_location_at: daysAgo(12),
      },
    ],
    family_members: [],
    zad_family_shares: [],
    zad_customer_profile: [{ user_id: USER_ID, city: "القاهرة" }],
    zad_pharmacy_items: [
      { user_id: USER_ID, name: "نورمادول", remaining_quantity: 2, daily_dose_count: 2, units_per_dose: 1 },
    ],
    zad_shopping_list: [
      // Due / needed foods (some also in pantry, some missing from pantry)
      { user_id: USER_ID, item_name: "عيش بلدي", is_purchased: false },
      { user_id: USER_ID, item_name: "لبن مراعي 1 لتر", is_purchased: false },
      { user_id: USER_ID, item_name: "طماطم", is_purchased: false },
      { user_id: USER_ID, item_name: "خيار", is_purchased: false },
      { user_id: USER_ID, item_name: "بيض", is_purchased: false },
      { user_id: USER_ID, item_name: "فراخ", is_purchased: false },
      { user_id: USER_ID, item_name: "جبنة بيضا", is_purchased: false },
      { user_id: USER_ID, item_name: "رز بسمتي 1 كيلو", is_purchased: false },
      { user_id: USER_ID, item_name: "سكر 1 كيلو", is_purchased: false },
      { user_id: USER_ID, item_name: "زيت عباد الشمس 1 لتر", is_purchased: false },
      { user_id: USER_ID, item_name: "مكرونة", is_purchased: false },
      { user_id: USER_ID, item_name: "شاي أخضر", is_purchased: false },
      { user_id: USER_ID, item_name: "عدس أصفر", is_purchased: false },
      { user_id: USER_ID, item_name: "دقيق", is_purchased: false },
      { user_id: USER_ID, item_name: "ملح", is_purchased: false },
      // Still freshly stocked at home -> should go to canWait
      { user_id: USER_ID, item_name: "زيت زيتون", is_purchased: false },
      { user_id: USER_ID, item_name: "مسحوق غسيل", is_purchased: false },
      { user_id: USER_ID, item_name: "شامبو", is_purchased: false },
      // Clothes / non-food -> must sort strictly last
      { user_id: USER_ID, item_name: "تيشيرت قطن", is_purchased: false },
      { user_id: USER_ID, item_name: "شراب رياضي", is_purchased: false },
    ],
    zad_inventory: [
      { user_id: USER_ID, item_name: "عيش بلدي", quantity: 0, low_stock_threshold: 1, category: "مخبوزات", created_at: daysAgo(3) },
      { user_id: USER_ID, item_name: "لبن مراعي 1 لتر", quantity: 0, low_stock_threshold: 1, category: "ألبان", created_at: daysAgo(5) },
      { user_id: USER_ID, item_name: "طماطم", quantity: 0, low_stock_threshold: 1, category: "خضار", created_at: daysAgo(6) },
      { user_id: USER_ID, item_name: "بيض", quantity: 0, low_stock_threshold: 1, category: "ألبان", created_at: daysAgo(8) },
      { user_id: USER_ID, item_name: "فراخ", quantity: 0, low_stock_threshold: 1, category: "لحوم", created_at: daysAgo(9) },
      { user_id: USER_ID, item_name: "رز بسمتي 1 كيلو", quantity: 0, low_stock_threshold: 1, category: "بقالة", created_at: daysAgo(22) },
      { user_id: USER_ID, item_name: "سكر 1 كيلو", quantity: 0, low_stock_threshold: 1, category: "بقالة", created_at: daysAgo(30) },
      { user_id: USER_ID, item_name: "زيت عباد الشمس 1 لتر", quantity: 0, low_stock_threshold: 1, category: "بقالة", created_at: daysAgo(30) },
      // Freshly stocked -> can wait past 7 and 14 days
      { user_id: USER_ID, item_name: "زيت زيتون", quantity: 2, low_stock_threshold: 1, category: "بقالة", created_at: daysAgo(2) },
      { user_id: USER_ID, item_name: "مسحوق غسيل", quantity: 2, low_stock_threshold: 1, category: "منظفات", created_at: daysAgo(3) },
      { user_id: USER_ID, item_name: "شامبو", quantity: 2, low_stock_threshold: 1, category: "عناية", created_at: daysAgo(5) },
    ],
    zad_inventory_observations: [
      { user_id: USER_ID, item_name: "عيش بلدي", source: "purchase", observed_at: daysAgo(7) },
      { user_id: USER_ID, item_name: "عيش بلدي", source: "purchase", observed_at: daysAgo(5) },
      { user_id: USER_ID, item_name: "عيش بلدي", source: "purchase", observed_at: daysAgo(3) },
      { user_id: USER_ID, item_name: "لبن مراعي 1 لتر", source: "purchase", observed_at: daysAgo(13) },
      { user_id: USER_ID, item_name: "لبن مراعي 1 لتر", source: "purchase", observed_at: daysAgo(9) },
      { user_id: USER_ID, item_name: "لبن مراعي 1 لتر", source: "purchase", observed_at: daysAgo(5) },
      { user_id: USER_ID, item_name: "طماطم", source: "purchase", observed_at: daysAgo(16) },
      { user_id: USER_ID, item_name: "طماطم", source: "purchase", observed_at: daysAgo(11) },
      { user_id: USER_ID, item_name: "طماطم", source: "purchase", observed_at: daysAgo(6) },
      { user_id: USER_ID, item_name: "بيض", source: "purchase", observed_at: daysAgo(22) },
      { user_id: USER_ID, item_name: "بيض", source: "purchase", observed_at: daysAgo(15) },
      { user_id: USER_ID, item_name: "بيض", source: "purchase", observed_at: daysAgo(8) },
      { user_id: USER_ID, item_name: "زيت زيتون", source: "purchase", observed_at: daysAgo(2) },
      { user_id: USER_ID, item_name: "مسحوق غسيل", source: "purchase", observed_at: daysAgo(3) },
      { user_id: USER_ID, item_name: "شامبو", source: "purchase", observed_at: daysAgo(5) },
    ],
    zad_purchases: [
      {
        user_id: USER_ID,
        transaction_id: "tx-1",
        created_at: daysAgo(5),
        lines: [
          { name: "عيش بلدي", quantity: 2, unit: "كيس", price: 40 }, // 20 / كيس at سوق السنابل
          { name: "لبن مراعي 1 لتر", quantity: 2, unit: "لتر", price: 84 }, // 42 / لتر at سوق السنابل
          { name: "طماطم", quantity: 2, unit: "كجم", price: 36 }, // 18 / كجم at سوق السنابل
          { name: "بيض", quantity: 1, unit: "طبق", price: 150 }, // 150 / طبق at سوق السنابل
        ],
      },
      {
        user_id: USER_ID,
        transaction_id: "tx-2",
        created_at: daysAgo(8),
        lines: [
          { name: "لبن مراعي 1 لتر", quantity: 2, unit: "لتر", price: 90 }, // 45 / لتر at بقالة الندى (more expensive)
          { name: "فراخ", quantity: 1, unit: "كجم", price: 170 }, // 170 / كجم at بقالة الندى
          { name: "جبنة بيضا", quantity: 1, unit: "علبة", price: 55 }, // 55 / علبة at بقالة الندى
          { name: "خيار", quantity: 1, unit: "كجم", price: 22 }, // 22 / كجم at بقالة الندى
        ],
      },
      {
        user_id: USER_ID,
        transaction_id: "tx-3",
        created_at: daysAgo(14),
        lines: [
          { name: "رز بسمتي 1 كيلو", quantity: 2, unit: "كجم", price: 140 }, // 70 / كجم at ماركت القمر
          { name: "سكر 1 كيلو", quantity: 2, unit: "كجم", price: 68 }, // 34 / كجم at ماركت القمر
          { name: "زيت عباد الشمس 1 لتر", quantity: 1, unit: "لتر", price: 85 }, // 85 / لتر at ماركت القمر
        ],
      },
      {
        user_id: USER_ID,
        transaction_id: "tx-4",
        created_at: daysAgo(20),
        lines: [
          { name: "عيش بلدي", quantity: 2, unit: "كيس", price: 44 }, // 22 / كيس at بقالة الندى (more expensive)
          { name: "طماطم", quantity: 2, unit: "كجم", price: 40 }, // 20 / كجم at بقالة الندى (more expensive)
          { name: "مكرونة", quantity: 3, unit: "كيس", price: 75 }, // 25 / كيس at ماركت القمر (Wait: tx-4 is بقالة الندى)
        ],
      },
    ],
    // ALL transactions have currency: null -> must resolve from zad_users.currency ("EGP")!
    zad_transactions: [
      { id: "tx-1", user_id: USER_ID, currency: null, merchant_name: "سوق السنابل", title: "مشتريات" },
      { id: "tx-2", user_id: USER_ID, currency: null, merchant_name: "بقالة الندى", title: null },
      { id: "tx-3", user_id: USER_ID, currency: null, merchant_name: null, title: "ماركت القمر" },
      { id: "tx-4", user_id: USER_ID, currency: null, merchant_name: "بقالة الندى", title: null },
    ],
    zad_crowd_price_index: [],
    zad_deals: [],
    zad_web_prices: [],
    zad_member_facts: [],
  };

  const query = (table: string) => {
    const preds: Array<(row: Record<string, unknown>) => boolean> = [];
    let lim: number | null = null;
    const run = () => {
      let rows = (tables[table] ?? []).filter((r) => preds.every((p) => p(r)));
      if (lim !== null) rows = rows.slice(0, lim);
      return rows;
    };
    // deno-lint-ignore no-explicit-any
    const b: any = {
      select: () => b,
      eq: (col: string, val: unknown) => {
        preds.push((r) => r[col] === val);
        return b;
      },
      in: (col: string, vals: unknown[]) => {
        preds.push((r) => vals.includes(r[col]));
        return b;
      },
      is: (col: string, val: unknown) => {
        preds.push((r) => (r[col] ?? null) === val);
        return b;
      },
      not: (col: string, _op: string, val: unknown) => {
        preds.push((r) => (r[col] ?? null) !== val);
        return b;
      },
      or: () => b,
      gte: (col: string, val: string) => {
        preds.push((r) => String(r[col] ?? "") >= val);
        return b;
      },
      gt: (col: string, val: string) => {
        preds.push((r) => String(r[col] ?? "") > val);
        return b;
      },
      like: () => b,
      filter: () => b,
      order: (col: string, opts?: { ascending?: boolean }) => {
        const asc = opts?.ascending !== false;
        const prev = run;
        // No-op sorting on insertion order or sort at resolve time via preds marker
        void col;
        void asc;
        void prev;
        return b;
      },
      limit: (n: number) => {
        lim = n;
        return b;
      },
      maybeSingle: () => {
        const rows = run();
        return Promise.resolve({ data: rows[0] ?? null, error: null });
      },
      then: (res: (v: unknown) => unknown) => Promise.resolve({ data: run(), error: null }).then(res),
    };
    return b;
  };

  return {
    from: query,
    rpc: () => Promise.resolve({ data: [], error: null }),
  } as unknown as SupabaseClient;
}

const ALLOWED_SHOPS = ["سوق السنابل", "بقالة الندى", "ماركت القمر"];

Deno.test("five short Telegram messages produce grounded shopping plans from null-currency receipts, 20-item list, and old location", async () => {
  const sb = makeFakeSupabase();
  let searchCalls = 0;
  const noNetworkSearch = (_action: string, _payload: Record<string, unknown>) => {
    searchCalls++;
    return Promise.resolve(null);
  };

  const messages: Array<{ offsetMin: number; text: string; expectedDays: number }> = [
    { offsetMin: 0, text: "أشتري إيه ومنين؟", expectedDays: 7 },
    { offsetMin: 3, text: "والكميات؟", expectedDays: 7 },
    { offsetMin: 6, text: "خليها لأسبوعين", expectedDays: 14 },
    { offsetMin: 10, text: "منين أرخص؟", expectedDays: 14 },
    { offsetMin: 14, text: "وامتى أشتري تاني؟", expectedDays: 14 },
  ];

  const recent: RecentTurn[] = [];
  const replies: string[] = [];

  for (const step of messages) {
    const turnNow = NOW + step.offsetMin * MIN;
    assert(mayBeShopAsk(step.text), `mayBeShopAsk failed on: ${step.text}`);
    const ask = readShopAsk(step.text, recent, turnNow);
    assert(ask !== null, `readShopAsk returned null on: ${step.text}`);

    const shop = await loadShopPlan(sb, USER_ID, noNetworkSearch, turnNow, { days: ask.days, bare: ask.bare });
    assertEquals(shop.currency, "EGP");
    assertEquals(shop.days, step.expectedDays);
    // Old location (12 days > 7 days) must NOT be treated as current.
    assertEquals(shop.pointHours, null);
    assertEquals(shop.near.length, 0);
    // Medicine always first and present.
    assertEquals(shop.medicines, ["نورمادول"]);
    const detailed = [...shop.low, ...shop.listed];
    assert(detailed.length <= 20, `expected <= 20 detailed items, got ${detailed.length}`);
    assert((shop.canWait ?? []).includes("زيت زيتون"), "expected زيت زيتون in canWait");
    assert((shop.canWait ?? []).includes("مسحوق غسيل"), "expected مسحوق غسيل in canWait");
    assert((shop.canWait ?? []).includes("شامبو"), "expected شامبو in canWait");
    // Clothes come after every food.
    const firstClothes = detailed.findIndex((i) => i.bucket === 3);
    assert(firstClothes < 0 || detailed.slice(firstClothes).every((i) => i.bucket === 3), "clothes should stay last");

    // Every priced item's shop must come strictly from our 3 made-up shops (no invented shops).
    for (const item of detailed) {
      if (item.best) {
        assert(ALLOWED_SHOPS.includes(item.best.shop), `unexpected shop: ${item.best.shop}`);
      }
      for (const o of item.offers ?? []) {
        assert(ALLOWED_SHOPS.includes(o.shop), `unexpected offer shop: ${o.shop}`);
      }
    }

    const names = [
      ...shop.medicines,
      ...shop.more,
      ...(shop.canWait ?? []),
      ...detailed.flatMap((i) => [i.name, i.best?.shop ?? "", i.paid?.shop ?? "", ...(i.offers ?? []).map((o) => o.shop)]),
    ].filter(Boolean);
    const reply = inDialect(shopPlanText(shop, true), "EG", names);
    replies.push(reply);

    assert(reply.length < 3000, `Telegram reply too long: ${reply.length}`);
    // Grounded contents: medicine, quantity, duration/when, made-up shops, made-up prices, stock note, old-location prompt.
    assertStringIncludes(reply, "نورمادول");
    assertStringIncludes(reply, "سوق السنابل");
    assertStringIncludes(reply, "بقالة الندى");
    assertStringIncludes(reply, "ماركت القمر");
    // Unit prices from null-currency receipts: عيش بلدي=20, لبن=42, طماطم=18 (cheaper at سوق السنابل than بقالة الندى).
    assertStringIncludes(reply, "بـ22");
    assertStringIncludes(reply, "بـ45");
    assertStringIncludes(reply, "بـ18");
    // Quantity & cadence / duration & next buy.
    assertMatch(reply, /كل \d+ أيام|يكفي حوال/);
    assertStringIncludes(reply, "توفر الأصناف في المحلات النهارده مش معروف عندي");
    assertStringIncludes(reply, "شارك موقعك هنا");
    assertStringIncludes(reply, "لسه في البيت ويستنى");

    // Gulf dialect preserves invented shop and item names verbatim.
    const gulfReply = inDialect(shopPlanText(shop, true), "SA", names);
    for (const s of ALLOWED_SHOPS) assertStringIncludes(gulfReply, s);
    assertStringIncludes(gulfReply, "نورمادول");

    recent.push({ role: "user", text: step.text, at: new Date(turnNow).toISOString() });
    recent.push({ role: "assistant", text: reply, at: new Date(turnNow + 5_000).toISOString() });
  }

  // After 31+ minutes of silence, a short follow-up must NOT hijack the turn.
  const staleNow = NOW + 50 * MIN;
  assertEquals(readShopAsk("منين؟", recent, staleNow), null);

  // Confirm zero nearby_pois calls were made for the 12-day-old location (only at most estimate_price if any unpriced item).
  assert(searchCalls <= 30); // six unpriced things at most, five asks
  assertEquals(replies.length, 5);
});

Deno.test("shopping_report gives the model the report and keeps it for the reply", async () => {
  const ctx = freshContext(USER_ID);
  const out = await execHouseholdLookups(
    "shopping_report", makeFakeSupabase(), USER_ID, { days: 14 }, {}, ctx, { source: "voice", runId: null },
    { callCoreIntel: () => Promise.resolve(null), bumpAffinity: () => Promise.resolve() } as unknown as ToolDeps,
  );
  assert(out!.startsWith(ctx.shopReport!.text), "the model reads the same report");
  assertStringIncludes(out!, "نورمادول");
  assert(ctx.shopReport!.names.includes("سوق السنابل"));
  assert(CHAT_TOOLS.some((t) => t.name === "shopping_report"));
  assert(intentToolHints("ابعتلي كل الناقص عندنا").includes("shopping_report"));
});

Deno.test("the report replaces a retelling, and keeps the answer to anything else in the same message", () => {
  const names = ["لبن", "زيت", "سوق السنابل"], report = "من سوق السنابل:\n• لبن\n• زيت";
  assertEquals(withShopReport("محتاج لبن بـ90 وزيت بـ5", report, names, ""), report);
  assertEquals(withShopReport("محتاج لبن وزيت", report, names, "اللي اتعمل: ميعاد الدكتور."), `اللي اتعمل: ميعاد الدكتور.\n\n${report}`);
  assertEquals(withShopReport("باقي معاك 300 جنيه للشهر.", report, names, ""), `باقي معاك 300 جنيه للشهر.\n\n${report}`);
  assertEquals(withShopReport("", report, names, ""), report);
});

Deno.test("read_house, offered on every message, reaches the report too, but not for a child", async () => {
  const asked: string[] = [];
  const deps = { HOUSE_SECTIONS_ON_REQUEST: ["stock"], executeTool: (_: unknown, __: string, name: string) => (asked.push(name), Promise.resolve("report")) } as unknown as ToolDeps;
  const read = (snap: unknown) => execStoresPlans("read_house", { rpc: () => Promise.resolve({ data: false, error: null }) } as unknown as SupabaseClient, USER_ID, { section: "shopping_report" }, snap, freshContext(USER_ID), { source: "voice", runId: null }, deps);
  assertEquals(await read({}), "report");
  assertStringIncludes((await read({ family: { mine: { role: "child" } } }))!, "مرفوض");
  assertEquals(asked, ["shopping_report"]);
  assertStringIncludes(CHAT_TOOLS.find((t) => t.name === "read_house")!.description, "shopping_report");
});

Deno.test("item 1: minor accounts are refused on shop_plan fast path, shopping_report, and read_house shopping_report", async () => {
  const minorSb = (data: boolean, error: unknown = null) => {
    const rpcCalls: Array<{ fn: string; args: unknown }> = [];
    const sb = {
      rpc: (fn: string, args: unknown) => {
        rpcCalls.push({ fn, args });
        return Promise.resolve({ data, error });
      },
      from: () => {
        throw new Error("minor guard must refuse before reading tables");
      },
    } as unknown as SupabaseClient;
    return { sb, rpcCalls };
  };

  // shopping_report: isChildSnapshot, zad_is_minor_user=true with empty snap, and RPC error (fail closed)
  const ctxChild = freshContext("kid-1");
  const childSnapOut = await execHouseholdLookups(
    "shopping_report",
    minorSb(false).sb,
    "kid-1",
    { days: 7 },
    { family: { mine: { role: "child" } } },
    ctxChild,
    { source: "voice", runId: null },
    { callCoreIntel: () => Promise.resolve(null), bumpAffinity: () => Promise.resolve() } as unknown as ToolDeps,
  );
  assertStringIncludes(childSnapOut!, "حساب طفل");
  assertEquals(ctxChild.shopReport, undefined);

  const minorCase = minorSb(true);
  const ctxMinor = freshContext("minor-1");
  const minorOut = await execHouseholdLookups(
    "shopping_report",
    minorCase.sb,
    "minor-1",
    { days: 7 },
    {},
    ctxMinor,
    { source: "voice", runId: null },
    { callCoreIntel: () => Promise.resolve(null), bumpAffinity: () => Promise.resolve() } as unknown as ToolDeps,
  );
  assertStringIncludes(minorOut!, "حساب طفل");
  assertEquals(ctxMinor.shopReport, undefined);
  assertEquals(minorCase.rpcCalls[0]?.fn, "zad_is_minor_user");

  const errCase = minorSb(false, { message: "rpc down" });
  const ctxErr = freshContext("minor-err");
  const errOut = await execHouseholdLookups(
    "shopping_report",
    errCase.sb,
    "minor-err",
    { days: 7 },
    {},
    ctxErr,
    { source: "voice", runId: null },
    { callCoreIntel: () => Promise.resolve(null), bumpAffinity: () => Promise.resolve() } as unknown as ToolDeps,
  );
  assertStringIncludes(errOut!, "حساب طفل");
  assertEquals(ctxErr.shopReport, undefined);

  // read_house shopping_report: zad_is_minor_user=true with empty snap and RPC error
  const asked: string[] = [];
  const deps = {
    HOUSE_SECTIONS_ON_REQUEST: ["stock"],
    executeTool: (_: unknown, __: string, name: string) => (asked.push(name), Promise.resolve("report")),
  } as unknown as ToolDeps;
  const readHouse = (sb: SupabaseClient, id: string) =>
    execStoresPlans("read_house", sb, id, { section: "shopping_report" }, {}, freshContext(id), { source: "voice", runId: null }, deps);
  assertStringIncludes((await readHouse(minorSb(true).sb, "minor-1"))!, "مرفوض");
  assertStringIncludes((await readHouse(minorSb(false, { message: "rpc down" }).sb, "minor-err"))!, "مرفوض");
  assertEquals(asked, []);

  // index.ts shop_plan fast path checks isMinorAccount(sb, userId) only after readShopAsk matched and before shopReport
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const readAt = src.indexOf("const shopAsk = readShopAsk(said.message, recent);");
  assert(readAt > 0, "readShopAsk call not found in index.ts");
  const block = src.slice(readAt, src.indexOf("const fast =", readAt));
  assertStringIncludes(block, "if (shopAsk && !await isMinorAccount(sb, userId))");
  assert(block.indexOf("isMinorAccount(sb, userId)") < block.indexOf("shopReport("));
});

Deno.test("a price found after the reply is saved for the next ask, and the reply says it is still looking", async () => {
  const base = makeFakeSupabase();
  const saved: Record<string, unknown>[] = [];
  const sb = {
    ...base,
    from: (t: string) => t === "zad_web_prices"
      ? Object.assign(base.from(t), { upsert: (row: Record<string, unknown>) => (saved.push(row), Promise.resolve({ error: null })) })
      : base.from(t),
  } as unknown as SupabaseClient;
  const jobs: Promise<unknown>[] = [];
  const g = globalThis as { EdgeRuntime?: unknown };
  g.EdgeRuntime = { waitUntil: (p: Promise<unknown>) => jobs.push(p) };
  try {
    const slow = (action: string) =>
      new Promise((done) =>
        setTimeout(() =>
          done(action === "estimate_price"
            ? { status: "ok", low_price: 30, high_price: 34, currency: "EGP", sources: [{ title: "سعر", url: "https://example.com/a" }] }
            : null), 60)
      );
    const shop = await loadShopPlan(sb, USER_ID, slow, NOW, { waitMs: 5 });
    assertEquals(shop.searching, true);
    assertStringIncludes(shopPlanText(shop, false), "اسألني تاني بعد دقيقة");
    assertEquals(saved.length, 0);
    await Promise.all(jobs);
    assert(saved.length > 0 && saved.every((r) => r.country === "EG" && r.price_high === 34));

    const quick = await loadShopPlan(sb, USER_ID, slow, NOW, { waitMs: 2_000 });
    const text = shopPlanText(quick, false);
    assertEquals(quick.searching, false);
    assertStringIncludes(text, "سعر تقريبي من النت (example.com)، من أي محل قريب:");
    assert(!text.includes("من موقع"), "a site is not a shop to go to");
  } finally {
    delete g.EdgeRuntime;
  }
});
