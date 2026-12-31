import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  type ChatCodeRow,
  type ChatDealRow,
  describeChatDeals,
  matchChatDeals,
  matchSheinOffers,
  matchSheinPicks,
  type SheinPickRow,
  sheinPickLink,
  type SheinOfferRow,
} from "./chatDeals.ts";
import { codeStoreKey } from "./dealCodes.ts";
import { intentToolHints } from "./specialists.ts";

const deal = (store: string, item: string, price: number, before: number | null, url = "https://www.instagram.com/p/a/"): ChatDealRow =>
  ({ store, item_name: item, price, price_before: before, currency: "SAR", source_kind: "instagram", source_url: url, valid_until: "2026-11-20" });
const code = (store: string, c: string, pct: number): ChatCodeRow =>
  ({ store, store_key: codeStoreKey(store), code: c, discount_percent: pct, discount_amount: null, currency: "SAR", min_order: 50, valid_until: null, source_url: "https://www.instagram.com/reel/r/" });

const DEALS = [
  deal("كارفور", "زيت عافية 1.5 لتر", 25, 35), deal("بنده", "زيت عافية 1.5 لتر", 27, 30),
  deal("كيتا", "وجبة برجر", 19, 39), deal("كارفور", "أرز بسمتي 5 كيلو", 60, 70), deal("كارفور", "سكر 1 كيلو", 4, 5),
];
const CODES = [code("كيتا", "KEETA30", 30), code("نينجا", "NINJA10", 10)];

Deno.test("find_deals: by store, by item, or the strongest in the country — biggest saving first", () => {
  assertEquals(matchChatDeals(DEALS, CODES, "كيتا", "").deals.map((d) => d.item_name), ["وجبة برجر"]);
  assertEquals(matchChatDeals(DEALS, CODES, "كيتا", "").codes.map((c) => c.code), ["KEETA30"]);
  assertEquals(matchChatDeals(DEALS, CODES, "", "زيت").deals.map((d) => d.store), ["كارفور", "بنده"]);
  const all = matchChatDeals(DEALS, CODES, "", "");
  assertEquals(all.deals[0].item_name, "وجبة برجر"); // 51%
  assertEquals(all.deals.filter((d) => d.store === "كارفور").length, 2); // a store twice at most when none was asked
  assertEquals(all.codes.length, 2);
});

Deno.test("find_deals: the answer lists prices and links first, and never lets the budget withhold them", () => {
  const text = describeChatDeals(matchChatDeals(DEALS, CODES, "كيتا", ""), "كيتا", "");
  assertStringIncludes(text, "وجبة برجر — كيتا: 19 SAR بدل 39 (خصم 51٪)");
  assertStringIncludes(text, "https://www.instagram.com/p/a/");
  assertStringIncludes(text, "كود KEETA30 — كيتا: 30٪ على طلب 50 أو أكتر");
  assertStringIncludes(text, "الميزانية مش سبب");
  assertStringIncludes(describeChatDeals({ deals: [], codes: [] }, "هرفي", ""), "مفيش عروض متخزنة شغالة في هرفي");
});

Deno.test("find_deals is offered when he asks for offers or a code — not on a bank deduction", () => {
  for (const m of ["هاتلي عروض كيتا", "فيه عروض إيه النهارده؟", "دورلي على عرض على الزيت", "في كود خصم لطلبات؟", "عايز كوبون نون"]) {
    assert(intentToolHints(m).includes("find_deals"), m);
  }
  for (const m of ["اتخصم مني 50 جنيه", "مرحبا", "صرفت 200 على الغدا"]) {
    assert(!intentToolHints(m).includes("find_deals"), m);
  }
});

Deno.test("find_deals: «المقاضي» asks for everything, not an item of that name", () => {
  assertEquals(matchChatDeals(DEALS, CODES, "", "المقاضي").deals.length, matchChatDeals(DEALS, CODES, "", "").deals.length);
  assertEquals(matchChatDeals(DEALS, CODES, "", "خزين البيت").deals.length > 0, true);
});

const ONE = "https://onelink.shein.com/60/67x9gydalfpz?ismg_ol=4TYBWTPjnSB_01_KOC-C";
const shein = (title: string, url = ONE, code: string | null = null): SheinOfferRow =>
  ({ title, affiliate_url: url, coupon_code: code, category: "fashion_home" });
const SHEIN = [
  shein("فستان صيفي مشجر"), shein("طقم ولادي أطفال قطن", "https://onelink.shein.com/60/kids1"), shein("مفارش سرير ٦ قطع", "https://onelink.shein.com/60/home1"),
  shein("بلوزة", "https://ar.shein.com/p-1.html?aff_id=4559428113"), // not a dashboard link
];

Deno.test("find_deals: SHEIN answers fashion, kids and home — not groceries, not another store", () => {
  assertEquals(matchSheinOffers(SHEIN, "", "لبس أطفال").map((o) => o.title)[0], "طقم ولادي أطفال قطن");
  assertEquals(matchSheinOffers(SHEIN, "شي ان", "").length, 3);
  assertEquals(matchSheinOffers(SHEIN, "", ""), []);
  assertEquals(matchSheinOffers(SHEIN, "", "زيت"), []);
  assertEquals(matchSheinOffers(SHEIN, "كارفور", "فستان"), []);
  // A link that is not SHEIN's dashboard link never reaches the customer.
  assert(!matchSheinOffers(SHEIN, "shein", "").some((o) => o.affiliate_url.includes("aff_id")));
});

Deno.test("SHEIN board: duplicate links shown once", () => {
  const rows = [
    shein("Title 1", ONE),
    shein("Title 2", ONE),
    shein("Title 3", "https://onelink.shein.com/60/other"),
  ];
  const result = matchSheinOffers(rows, "shein", "");
  assertEquals(result.length, 2);
  const urls = result.map((r) => r.affiliate_url.trim());
  assertEquals(urls.length, new Set(urls).size);
});

Deno.test("find_deals: a SHEIN link goes out letter for letter, with the commission said and no referral code", () => {
  const out = describeChatDeals({ deals: [], codes: [], shein: [shein("فستان صيفي", ONE, "SUMMER10")] }, "", "فستان");
  assertStringIncludes(out, ONE);
  assertStringIncludes(out, "بالحرف");
  assertStringIncludes(out, "عمولة");
  assertStringIncludes(out, "كود خصم للمشتري: SUMMER10");
  assert(!out.includes("B8U6U"));
});

Deno.test("find_deals asks for prices only when it found one", () => {
  const link = describeChatDeals({ deals: [], codes: [], shein: [shein("بيجامة قطن")] }, "", "بيجامة");
  assertStringIncludes(link, "ماتقولش «بأسعارها»");
  assert(!link.includes("بأسعارهم"));
  const priced = describeChatDeals({ deals: [{ item_name: "لبن", store: "محل", price: 40, currency: "EGP" }], codes: [] } as never, "", "لبن");
  assertStringIncludes(priced, "بأسعارهم");
});

Deno.test("find_deals is offered on SHEIN or clothes and home asked for", () => {
  for (const m of ["عايز فستان من شي ان", "عندك حاجة من shein؟", "عايزة لبس للعيال", "محتاج مفارش جديدة"]) {
    assert(intentToolHints(m).includes("find_deals"), m);
  }
  assert(!intentToolHints("لبست الجاكيت النهارده").includes("find_deals"));
});

Deno.test("م٦.١: عرض الصنف الناقص بيتقدّم، ومن غير ناقص الترتيب زي ما هو", async () => {
  const { matchOwnOffers } = await import("./chatDeals.ts");
  const row = (item: string, pct: number) => ({ store: "نون", item, discount_percent: pct, discount_amount: null, currency: null, code: null, link: null, expires_at: "2099-01-01" });
  const rows = [row("شاي", 20), row("رز", 10)];
  assertEquals(matchOwnOffers(rows, "", "").map((r) => r.item), ["شاي", "رز"]);
  assertEquals(matchOwnOffers(rows, "", "", 5, ["رز"]).map((r) => r.item), ["رز", "شاي"]);
});

const pick = (title: string, reason: string, url = ONE): SheinPickRow =>
  ({ title, price: null, currency: null, reason, web_url: url, app_url: url });

Deno.test("find_deals: SHEIN picks put the needed first, work for any country, and carry only dashboard deep links", () => {
  const rows = [pick("فستان", "trending"), pick("علب تخزين", "needed"), pick("بلوزة", "trending", "https://ar.shein.com/p-1.html?aff_id=1")];
  assertEquals(matchSheinPicks(rows, "", "").map((p) => p.title), ["علب تخزين"]);
  assertEquals(matchSheinPicks(rows, "", "زيت"), []);
  assertEquals(matchSheinPicks(rows, "كارفور", ""), []);
  assertEquals(sheinPickLink({ ...rows[0], app_url: null }), ONE);
  // a template-composed affiliate link (owner's host) passes; a plain shein.com page or http never does
  const composed = "https://aff.example/go?c=EGCODE&u=https%3A%2F%2Far.shein.com%2Fpdsearch%2Fx";
  assertEquals(sheinPickLink({ ...rows[0], app_url: null, web_url: composed }), composed);
  assertEquals(sheinPickLink({ ...rows[0], app_url: null, web_url: "https://ar.shein.com/p-1.html" }), null);
  assertEquals(sheinPickLink({ ...rows[0], app_url: null, web_url: "http://aff.example/x" }), null);
  // Egypt (or an unknown country) gets the same text: nothing in it names the Gulf.
  const text = describeChatDeals({ deals: [], codes: [], sheinPicks: matchSheinPicks(rows, "", "") }, "", "");
  assertStringIncludes(text, `- علب تخزين — SHEIN (محتاجه) — ${ONE}`);
  assert(!text.includes("السعودية"));
});

Deno.test("find_deals: the stored KFC menu-site row never reaches the answer; a flyer row does (E31-هـ)", async () => {
  const { findChatDeals } = await import("./chatDeals.ts");
  const fake = (tables: Record<string, unknown[]>) => {
    const chain = (data: unknown): unknown =>
      new Proxy({}, {
        get(_t, prop) {
          if (prop === "then") return (res: (v: unknown) => unknown) => Promise.resolve({ data, error: null }).then(res);
          if (prop === "maybeSingle") return () => chain(Array.isArray(data) ? data[0] ?? null : data);
          return () => chain(data);
        },
      });
    // deno-lint-ignore no-explicit-any
    return { from: (t: string) => chain(tables[t] ?? []), rpc: () => chain(null) } as any;
  };
  const kfc = {
    store: "كنتاكي", item_name: "بطاطس زنجر", price: 13, price_before: null, currency: "EGP", source_kind: "search",
    source_url: "https://arabicmenu.net/kfc-egypt-menu", valid_until: null, city: "",
  };
  const answer = (rows: unknown[]) => findChatDeals(fake({ zad_users: [{ country: "EG" }], zad_deals: rows }), "u", "كنتاكي", "");
  assert(!(await answer([kfc])).includes("بطاطس زنجر"));
  assertStringIncludes(await answer([{ ...kfc, source_kind: "flyer" }]), "بطاطس زنجر");
});

Deno.test("find_deals: a general ask with nothing tied to the user says so plainly", () => {
  assertStringIncludes(describeChatDeals({ deals: [], codes: [], shein: matchSheinOffers(SHEIN, "", "") }, "", ""), "مفيش عروض");
});

Deno.test("find_deals: a general ask drops trending SHEIN picks; asking SHEIN shows them, one per link", () => {
  const trend = [pick("بيجامة", "trending", "https://onelink.shein.com/62/a"), pick("مفارش", "trending", ONE), pick("علب", "trending", ONE)];
  assertEquals(matchSheinPicks(trend, "", ""), []);
  assertEquals(matchSheinPicks(trend, "شي ان", "").map((p) => p.title), ["بيجامة", "مفارش"]);
  assertEquals(matchSheinPicks([pick("فستان", "liked", "https://onelink.shein.com/62/b"), ...trend], "", "").map((p) => p.title), ["فستان"]);
});
