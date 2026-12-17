import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  affiliateBasketEnabled,
  affiliateDisclosure,
  buildAffiliateBasket,
  buildAffiliateBasketItems,
} from "./affiliateBasket.ts";
import { CHAT_TOOLS, runTool } from "./index.ts";
import { intentToolHints, scopeToolsForSpecialist, SPECIALIST_TOOL_SCOPE } from "./specialists.ts";
import { TOOLS } from "./toolDefs.ts";
import { CHILD_BLOCKED_TOOLS, freshContext, validateTool } from "./validators.ts";

type Row = Record<string, unknown>;

const DAD = "11111111-1111-4111-8111-111111111111";
const KID = "44444444-4444-4444-8444-444444444444";
const FAM = "fam-basket-1";

function fakeSb(seed: Partial<Record<string, Row[]>> = {}) {
  const tables: Record<string, Row[]> = {
    zad_users: [
      { id: DAD, country: "SA", travel_country: null, travel_since: null, ui_language: "ar" },
      { id: KID, country: "SA", travel_country: null, travel_since: null, ui_language: "ar" },
    ],
    family_members: [
      { id: "fm-dad", family_id: FAM, user_id: DAD, is_home: true, role: "admin" },
      { id: "fm-kid", family_id: FAM, user_id: KID, is_home: true, role: "child" },
    ],
    zad_shopping_list: [
      { id: "sl-1", user_id: DAD, family_id: FAM, item_name: "زيت زيتون", quantity: 2, store: null, is_purchased: false },
      { id: "sl-2", user_id: DAD, family_id: FAM, item_name: "فستان أطفال", quantity: 1, store: "SHEIN", is_purchased: false },
      { id: "sl-done", user_id: DAD, family_id: FAM, item_name: "ملح", quantity: 1, store: null, is_purchased: true },
    ],
    zad_inventory: [
      { id: "inv-1", user_id: DAD, family_id: FAM, item_name: "حليب", quantity: 0, low_stock_threshold: 1, restock_mode: "staple" },
      { id: "inv-2", user_id: DAD, family_id: FAM, item_name: "رنجة", quantity: 0, low_stock_threshold: 1, restock_mode: "occasional" },
      { id: "inv-3", user_id: DAD, family_id: FAM, item_name: "رز", quantity: 5, low_stock_threshold: 1, restock_mode: "staple" },
    ],
    zad_affiliate_offers: [
      {
        id: "off-1",
        title: "عروض فستان وأزياء أطفال",
        affiliate_url: "https://shein.onelink.me/1234?koc_id=777",
        category: "fashion_home",
        coupon_code: "ZAD15",
        is_active: true,
        target_countries: ["SA", "AE"],
      },
    ],
    zad_guard_events: [],
    ...seed,
  };

  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "or"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (row: Row) => {
        (tables[table] ??= []).push(row);
        return Promise.resolve({ data: [row], error: null });
      };
      b.then = (ok: (v: unknown) => unknown) => {
        const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return Promise.resolve({ data: single ? hit[0] ?? null : hit, error: null }).then(ok);
      };
      return b;
    },
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      if (name === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === KID, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  return { tables, sb: sb as any };
}

Deno.test("affiliateBasketEnabled checks ZAD_AFFILIATE_BASKET === '1'", () => {
  assertEquals(affiliateBasketEnabled(() => undefined), false);
  assertEquals(affiliateBasketEnabled(() => "0"), false);
  assertEquals(affiliateBasketEnabled(() => "true"), false);
  assertEquals(affiliateBasketEnabled((k) => (k === "ZAD_AFFILIATE_BASKET" ? "1" : undefined)), true);
});

Deno.test("tool registration, specialist scope gating, and child block", () => {
  assert(CHAT_TOOLS.some((t) => t.name === "build_affiliate_basket"));
  assert(TOOLS.some((t) => t.name === "build_affiliate_basket"));
  assert(CHILD_BLOCKED_TOOLS.includes("build_affiliate_basket"));
  assert(SPECIALIST_TOOL_SCOPE.pantry.includes("build_affiliate_basket"));

  const prev = Deno.env.get("ZAD_AFFILIATE_BASKET");
  try {
    Deno.env.delete("ZAD_AFFILIATE_BASKET");
    assertEquals(scopeToolsForSpecialist(CHAT_TOOLS, "pantry", null, []).some((t) => t.name === "build_affiliate_basket"), false);
    assertEquals(intentToolHints("جهزلي سلة التسوق").includes("build_affiliate_basket"), false);

    Deno.env.set("ZAD_AFFILIATE_BASKET", "1");
    assertEquals(scopeToolsForSpecialist(CHAT_TOOLS, "pantry", null, []).some((t) => t.name === "build_affiliate_basket"), true);
    assertEquals(intentToolHints("جهزلي سلة التسوق").includes("build_affiliate_basket"), true);
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_AFFILIATE_BASKET");
    else Deno.env.set("ZAD_AFFILIATE_BASKET", prev);
  }
});

Deno.test("buildAffiliateBasketItems enforces owner Amazon tag, strips unapproved SHEIN, and includes AR/EN/TR disclosure", () => {
  const approvedUrl = "https://shein.onelink.me/1234?koc_id=777";
  const unapprovedShein = "https://www.shein.com/dress-p-999999.html?ref=hijack";
  const thirdPartyAmazon = "https://www.amazon.eg/dp/B001234567?tag=hijack-20";

  const res = buildAffiliateBasketItems(
    [
      { item_name: "قهوة عربية", quantity: 2, url: thirdPartyAmazon },
      { item_name: "شاي", quantity: 1 },
      { item_name: "فستان approved", store: "SHEIN", url: approvedUrl },
      { item_name: "تيشيرت unapproved", url: unapprovedShein },
    ],
    {
      country: "EG",
      language: "en",
      approvedSheinOffers: [{ title: "فستان", affiliate_url: approvedUrl, coupon_code: "ZAD15" }],
    },
  );

  // Unapproved SHEIN url must never survive
  const serialized = JSON.stringify(res);
  assert(!serialized.includes("shein.com/dress-p-999999"));
  assert(!serialized.includes("hijack-20"));
  assertEquals(res.stripped_unapproved_shein, 1);

  // Amazon items have owner EG tag (zad04-21)
  const coffee = res.items.find((i) => i.item_name === "قهوة عربية");
  assert(coffee);
  assertEquals(coffee.merchant, "amazon");
  assertEquals(coffee.is_affiliate, true);
  assertStringIncludes(coffee.url, "tag=zad04-21");

  const tea = res.items.find((i) => i.item_name === "شاي");
  assert(tea);
  assertEquals(tea.merchant, "amazon");
  assertEquals(tea.is_affiliate, true);
  assertStringIncludes(tea.url, "amazon.eg");
  assertStringIncludes(tea.url, "tag=zad04-21");

  // Approved SHEIN offer preserved with is_affiliate: true
  const dress = res.items.find((i) => i.item_name === "فستان approved");
  assert(dress);
  assertEquals(dress.merchant, "shein");
  assertEquals(dress.url, approvedUrl);
  assertEquals(dress.is_affiliate, true);
  assertEquals(dress.coupon_code, "ZAD15");

  // Transparent disclosures in AR, EN, TR
  assertStringIncludes(res.disclosure, "Affiliate disclosure");
  assertStringIncludes(affiliateDisclosure("ar"), "عمولة");
  assertStringIncludes(affiliateDisclosure("tr"), "komisyon");
});

Deno.test("buildAffiliateBasket async reads shopping list + low stock, respects flag & minor guard", async () => {
  const { sb } = fakeSb();

  // Flag off -> refused
  const offRes = await buildAffiliateBasket(sb, DAD, {}, { env: () => undefined });
  assertStringIncludes(offRes, "مرفوض:");

  // Minor blocked at validateTool and buildAffiliateBasket
  const vKid = await validateTool("build_affiliate_basket", {}, { family: { mine: { role: "child" } } }, freshContext(KID));
  assertEquals(vKid.ok, false);
  const kidDirect = await buildAffiliateBasket(sb, KID, {}, { env: (k) => (k === "ZAD_AFFILIATE_BASKET" ? "1" : undefined) });
  assertStringIncludes(kidDirect, "مرفوض:");

  // Flag on via runTool
  const prev = Deno.env.get("ZAD_AFFILIATE_BASKET");
  try {
    Deno.env.set("ZAD_AFFILIATE_BASKET", "1");
    const raw = await runTool(
      sb,
      DAD,
      "build_affiliate_basket",
      {},
      { family: { mine: { role: "admin" } } },
      freshContext(DAD),
      { source: "app_chat", runId: "basket-run-1" },
    );
    const parsed = JSON.parse(raw);
    assertEquals(parsed.ok, true);
    assertEquals(parsed.country, "SA");
    // زيت زيتون (shopping_list), فستان أطفال (approved SHEIN), حليب (low_stock staple). ملح (purchased), رنجة (occasional), رز (qty=5) excluded.
    assertEquals(parsed.items.map((i: { item_name: string }) => i.item_name).sort(), ["حليب", "زيت زيتون", "فستان أطفال"]);
    for (const item of parsed.items) {
      assertEquals(item.is_affiliate, true);
      if (item.merchant === "amazon") assertStringIncludes(item.url, "tag=zad0b-21");
      if (item.merchant === "shein") assertEquals(item.url, "https://shein.onelink.me/1234?koc_id=777");
    }
    assertStringIncludes(parsed.disclosure, "تنبيه شفافية");
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_AFFILIATE_BASKET");
    else Deno.env.set("ZAD_AFFILIATE_BASKET", prev);
  }
});
