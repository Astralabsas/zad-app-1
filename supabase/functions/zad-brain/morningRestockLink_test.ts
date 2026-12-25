// لينك النواقص في تحية الصبح: حليب خلص من البيت ومفيش عرض أرخص ⇒ سطر «رابط شراكة»، مرة في اليوم للبيت.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { keepOneRestockLink, restockLine, restockLinks, withoutRestockLink, withRestockLine, withRestockUrl } from "./restockLink.ts";
import { buildMomentPrompt, morningFacts, momentSourceUrl, processVoiceMoments } from "./voiceMoments.ts";
import { dealSource } from "./tasteDeals.ts";
import { weatherSource } from "./weather.ts";

weatherSource.fetch = () => Promise.reject(new Error("no network in unit tests"));
dealSource.search = () => Promise.resolve(null);

type Tables = Record<string, unknown[]>;
function fakeSb(tables: Tables, rpcs: Record<string, unknown> = {}): SupabaseClient {
  const chain = (data: unknown): unknown =>
    new Proxy({}, {
      get(_t, prop) {
        if (prop === "then") {
          return (res: (v: unknown) => unknown, rej: (e: unknown) => unknown) => Promise.resolve({ data, error: null }).then(res, rej);
        }
        if (prop === "maybeSingle" || prop === "single") return () => chain(Array.isArray(data) ? data[0] ?? null : data);
        return () => chain(data);
      },
    });
  return { from: (t: string) => chain(tables[t] ?? []), rpc: (fn: string) => chain(rpcs[fn] ?? null) } as unknown as SupabaseClient;
}

const LOCAL = { date: "2026-10-05", time_zone: "Africa/Cairo", utc_offset: "+03:00" }; // a Monday
const FULL_PROFILE = { preferred_name: "سارة", gender: "female", household_role: "أم", pay_day: 25, cares_for: "ولدين", occupation: "مدرسة" };
const OK_BUDGET = { limit_confirmed: true, available: 5000, monthly_limit: 6000, threat: "SAFE", currency: "EGP" };
const BASE: Tables = {
  zad_customer_profile: [FULL_PROFILE],
  zad_users: [{ id: "u", country: "EG", created_at: "2025-01-01T00:00:00Z" }],
  zad_inventory: [{ item_name: "حليب", quantity: 0 }],
};
const link = async (tables: Tables = {}, budget: unknown = OK_BUDGET, local = LOCAL) =>
  (await morningFacts(fakeSb({ ...BASE, ...tables }, { zad_budget_state: budget }), "u", local)).restock_link as
    { item: string; url: string; key: string } | undefined;
const offer = (item: string, over: Record<string, unknown> = {}) =>
  ({ store: "كارفور", item_name: item, price: 30, price_before: 40, source_kind: "flyer", source_url: null, valid_until: "2099-01-01", city: null, ...over });
const priorLink = (over: Record<string, unknown> = {}, key = "حليب") =>
  ({ id: "m0", status: "sent", created_at: new Date().toISOString(), facts: { local_date: LOCAL.date, restock_link: { item: key, url: "https://x", key }, ...over } });

Deno.test("an item out at home with no cheaper offer gets one Amazon link, tagged by the customer's country", async () => {
  const eg = await link();
  assertEquals(eg?.item, "حليب");
  assertEquals(eg?.url, "https://www.amazon.eg/s?k=%D8%AD%D9%84%D9%8A%D8%A8&tag=zad04-21");
  const sa = await link({ zad_users: [{ id: "u", country: "SA" }] });
  assertEquals(sa?.url, "https://www.amazon.sa/s?k=%D8%AD%D9%84%D9%8A%D8%A8&tag=zad0b-21");
  // marketFor falls back to Saudi for any other country, which would pay nothing there: no link.
  assertEquals(await link({ zad_users: [{ id: "u", country: "AE" }] }), undefined);
  assertEquals(await link({ zad_users: [{ id: "u", country: null }] }), undefined);
  Deno.env.set("AMAZON_DOMAIN_AE", "www.amazon.ae");
  Deno.env.set("AMAZON_ASSOCIATE_TAG_AE", "zad-ae-21");
  try {
    assertEquals((await link({ zad_users: [{ id: "u", country: "AE" }] }))?.url.startsWith("https://www.amazon.ae/s?k="), true);
  } finally {
    Deno.env.delete("AMAZON_DOMAIN_AE");
    Deno.env.delete("AMAZON_ASSOCIATE_TAG_AE");
  }
});

Deno.test("a child account, a tight budget, an unknown budget and broke mode get no link", async () => {
  assertEquals(await link({ family_members: [{ family_id: "f", user_id: "u", role: "child" }] }), undefined);
  assertEquals((await link({ family_members: [{ family_id: "f", user_id: "u", role: "parent" }] }))?.item, "حليب");
  assertEquals(await link({}, { ...OK_BUDGET, threat: "OVER" }), undefined);
  assertEquals(await link({}, { ...OK_BUDGET, threat: "DANGER" }), undefined);
  assertEquals(await link({}, null), undefined);
  assertEquals(await link({ zad_broke_mode: [{ ends_at: new Date(Date.now() + 86_400_000).toISOString(), ended_at: null }] }), undefined);
});

Deno.test("once a day for the whole household, and the same item not again within a week", async () => {
  // another member's greeting today already carries one
  assertEquals(await link({ family_members: [{ family_id: "f", user_id: "u", role: "parent" }, { family_id: "f", user_id: "w", role: "parent" }], zad_voice_moments: [priorLink({}, "قهوة")] }), undefined);
  // a failed or skipped greeting never reached anyone
  assertEquals((await link({ zad_voice_moments: [priorLink({}, "حليب")].map((r) => ({ ...r, status: "failed" })) }))?.item, "حليب");
  // a link the reactive restock task already sent today
  assertEquals(await link({ agent_tasks: [{ id: "t" }] }), undefined);
  // yesterday: another item is fine, the same one waits
  const yesterday = priorLink({ local_date: "2026-10-04" });
  assertEquals(await link({ zad_voice_moments: [yesterday] }), undefined);
  const two = { zad_inventory: [{ item_name: "حليب", quantity: 0 }, { item_name: "قهوة", quantity: 0 }], zad_voice_moments: [yesterday] };
  assertEquals((await link(two))?.item, "قهوة");
});

Deno.test("a cheaper price anywhere blocks the item; the next shortage is tried, and a partner or paused source does not block", async () => {
  assertEquals(await link({ zad_deals: [offer("حليب جهينة")] }), undefined);
  const two = { zad_inventory: [{ item_name: "حليب", quantity: 0 }, { item_name: "قهوة", quantity: 0 }] };
  assertEquals((await link({ ...two, zad_deals: [offer("حليب جهينة")] }))?.item, "قهوة");
  assertEquals((await link({ zad_deals: [offer("حليب جهينة", { source_kind: "partner" })] }))?.item, "حليب");
  assertEquals((await link({ zad_deals: [offer("حليب جهينة", { price: 0 })] }))?.item, "حليب");
  assertEquals((await link({ zad_deals: [offer("زيت")] }))?.item, "حليب");
  const paused = await morningFacts(fakeSb({ ...BASE, zad_deals: [offer("حليب جهينة")] }, { zad_budget_state: OK_BUDGET, zad_deal_paused_sources: [{ source_kind: "flyer" }] }), "u", LOCAL);
  assertEquals((paused.restock_link as { item: string } | undefined)?.item, "حليب");
});

Deno.test("it replaces a staple deal, never a deal on something the house needs", async () => {
  const staple = { zad_deals: [offer("رز مصري")] };
  const withStaple = await morningFacts(fakeSb({ ...BASE, ...staple }, { zad_budget_state: OK_BUDGET }), "u", LOCAL);
  assertEquals([withStaple.taste_deal, (withStaple.restock_link as { item: string }).item], [undefined, "حليب"]);
  const needed = await morningFacts(fakeSb({ ...BASE, ...staple, zad_shopping_list: [{ item_name: "رز" }] }, { zad_budget_state: OK_BUDGET }), "u", LOCAL);
  assertEquals([(needed.taste_deal as { item: string }).item, needed.restock_link], ["رز مصري", undefined]);
});

Deno.test("the disclosure line says «رابط شراكة» only, and the speech and the model never see the link", () => {
  const f = { item: "حليب", url: "https://www.amazon.eg/s?k=x&tag=zad04-21", key: "حليب" };
  assertStringIncludes(restockLine("حليب"), "رابط شراكة");
  assertEquals(/عرض|أرخص|ارخص/.test(restockLine("حليب")), false);
  const out = withRestockLine({ text: "صباح الخير", speech: "صباح الخير يا سارة" }, { restock_link: f });
  assertEquals([out.text, out.speech], ["صباح الخير\nحليب خلص — رابط شراكة على أمازون", "صباح الخير يا سارة"]);
  assertEquals(withRestockLine({ text: "صباح الخير" } as { text: string; speech?: string }, { restock_link: f }).speech, "صباح الخير");
  assertEquals(out.text.includes("http"), false);
  assertEquals(withRestockUrl("نص", { restock_link: f }), `نص\n• حليب: ${f.url}`);
  assertEquals(restockLinks({ restock_link: f }), [{ name: "حليب", url: f.url }]);
  assertEquals(restockLinks({}), undefined);
  assertEquals(momentSourceUrl({ restock_link: f }), f.url);
  const facts = { local_date: "2026-10-05", restock_link: f };
  const p = buildMomentPrompt({ moment: "morning_greeting", facts: withoutRestockLink(facts) }, "EG", null, {});
  assertEquals((p.system + p.user).includes("amazon"), false);
});

Deno.test("two members racing: the sent one wins, else the smaller id; the other drops its link", async () => {
  const ours = (id: string) => ({ id, user_id: "u", facts: { local_date: LOCAL.date, restock_link: { item: "حليب", url: "https://x", key: "حليب" } } });
  const other = (id: string, status: string) => ({ id, status, created_at: new Date().toISOString(), facts: { local_date: LOCAL.date, restock_link: { key: "قهوة" } } });
  const keep = async (mine: string, theirs: Array<ReturnType<typeof other>>) =>
    "restock_link" in (await keepOneRestockLink(fakeSb({ zad_voice_moments: [{ ...ours(mine), status: "pending" }, ...theirs] }), ours(mine)));
  assertEquals(await keep("b", [other("a", "pending")]), false);
  assertEquals(await keep("a", [other("b", "pending")]), true);
  assertEquals(await keep("a", [other("b", "sent")]), false);
  assertEquals(await keep("a", [other("b", "failed")]), true);
});

// ── the delivery path: the line is appended to the text, the prompt and the speech are untouched ──
Deno.test("the greeting carries the line, its link rides on the push and Telegram, and the model never saw it", async () => {
  const f = { item: "حليب", url: "https://www.amazon.eg/s?k=x&tag=zad04-21", key: "حليب" };
  const row = { id: "m1", user_id: "u1", moment: "morning_greeting", status: "pending", attempts: 0, created_at: new Date().toISOString(), dedupe_key: "morning:2026-10-28",
    facts: { local_date: "2026-10-28", meds_today: [], time_zone: "Africa/Cairo", restock_link: f } };
  // Jordan: a dialect the model still writes the greeting for.
  const tables: Record<string, Array<Record<string, unknown>>> = { zad_voice_moments: [row], zad_users: [{ id: "u1", country: "JO", name: "سارة" }] };
  const sb = {
    from: (t: string) => {
      const q: Record<string, unknown> = {
        select: () => q, eq: () => q, gte: () => q, in: () => q, or: () => q, order: () => q, is: () => q, neq: () => q,
        limit: () => Object.assign(Promise.resolve({ data: tables[t] ?? [], error: null }), { maybeSingle: () => Promise.resolve({ data: null, error: null }) }),
        maybeSingle: () => Promise.resolve({ data: (tables[t] ?? [])[0] ?? null, error: null }),
        then: (res: (v: unknown) => unknown) => res({ data: tables[t] ?? [], error: null }),
        update: (values: Record<string, unknown>) => ({
          eq: () => values.status === "sending"
            ? { or: () => ({ select: () => Promise.resolve({ data: [{ id: "m1" }], error: null }) }) }
            : Promise.resolve({ error: null }),
        }),
        insert: () => Promise.resolve({ error: null }),
      };
      return q;
    },
  };
  let prompt = "";
  const calls: { device?: { body: string; data: Record<string, string> }; tg?: { body: string; speech: string; links: unknown } } = {};
  const res = await processVoiceMoments(sb as unknown as SupabaseClient, {
    now: () => Date.parse("2026-10-28T09:05:00Z"), timeZoneOf: () => Promise.resolve("Africa/Cairo"),
    compose: (s, u) => { prompt = s + u; return Promise.resolve('{"title":"صباح الخير","text":"صباح النور","speech":"صباح النور يا سارة"}'); },
    pushDevice: (_u, _t, body, data) => { calls.device = { body, data }; return Promise.resolve("sent"); },
    pushTelegram: (_u, _t, body, _v, _m, speech, _e, _id, links) => { calls.tg = { body, speech, links }; return Promise.resolve("delivered"); },
    hasChannel: () => Promise.resolve(true),
  });
  assertEquals(res.sent, 1);
  assertEquals(prompt.includes("amazon") || prompt.includes("restock_link"), false);
  assertEquals(calls.device?.body, "صباح النور\nحليب خلص — رابط شراكة على أمازون");
  assertEquals([calls.device?.data.source_url, calls.device?.data.route], [f.url, "home"]);
  assertEquals(calls.device?.data.speech, "صباح النور يا سارة");
  assertEquals(calls.tg?.links, [{ name: "حليب", url: f.url }]);
});
