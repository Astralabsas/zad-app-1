import { assertEquals } from "jsr:@std/assert@1";
import {
  commissionAmazonUrl, commissionTrackedUrl, commissionUrl, isOwnerAmazonUrl, isSheinProductCommissionUrl, sanitizeCommerceText,
  sheinProductCommissionUrl, sheinProductPage,
} from "./commissionLinks.ts";

const noEnv = () => undefined;
const ONE = "https://onelink.shein.com/60/67x9gydalfpz?ismg_ol=1";

Deno.test("eg and sa keep the page and take our tag", () => {
  assertEquals(
    commissionAmazonUrl("https://www.amazon.eg/dp/B0CHX3QBCH?tag=other-21", { env: noEnv }),
    "https://www.amazon.eg/dp/B0CHX3QBCH?tag=zad04-21",
  );
});

Deno.test("a store with no tag becomes a tagged search on the customer's market", () => {
  assertEquals(
    commissionAmazonUrl("https://www.amazon.com/s?k=milk&tag=x-20", { country: "EG", env: noEnv }),
    "https://www.amazon.eg/s?k=milk&tag=zad04-21",
  );
  assertEquals(
    commissionAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH", { country: "SA", env: noEnv }),
    "https://www.amazon.sa/s?k=B0CHX3QBCH&tag=zad0b-21",
  );
  assertEquals(commissionAmazonUrl("https://amzn.to/3abc", { country: "SA", env: noEnv }), "https://www.amazon.sa/deals?tag=zad0b-21");
});

Deno.test("a configured AMAZON_ASSOCIATE_TAG_<CC> tags that store", () => {
  const env = (k: string) => k === "AMAZON_ASSOCIATE_TAG_AE" ? "ae-21" : undefined;
  assertEquals(commissionAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH", { env }), "https://www.amazon.ae/dp/B0CHX3QBCH?tag=ae-21");
  assertEquals(isOwnerAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH?tag=ae-21", env), true);
  assertEquals(isOwnerAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH?tag=ae-21", noEnv), false);
});

Deno.test("chat text: every shop link is paid or gone", () => {
  const out = sanitizeCommerceText(
    `شوف www.amazon.com/dp/B0CHX3QBCH، أو amazon.eg\nSHEIN: https://ar.shein.com/p-1.html و shein.top/abc\nوالمعتمد ${ONE}`,
    { country: "SA", env: noEnv, allowedShein: [ONE] },
  );
  assertEquals(out, `شوف https://www.amazon.sa/s?k=B0CHX3QBCH&tag=zad0b-21، أو Amazon\nSHEIN و\nوالمعتمد ${ONE}`);
  const other = "الوصفة: https://www.youtube.com/watch?v=abcdefghijk و mail@amazon.example.org";
  assertEquals(sanitizeCommerceText(other, { env: noEnv }), other);
});

Deno.test("stored links: SHEIN without an affiliate link is dropped, others pass", () => {
  assertEquals(commissionUrl("https://ar.shein.com/p-1.html", { env: noEnv }), null);
  assertEquals(commissionUrl("https://go.example/r?u=https%3A%2F%2Far.shein.com%2Fp", { env: noEnv }), null);
  assertEquals(commissionUrl("https://www.carrefourksa.com/x", { env: noEnv }), "https://www.carrefourksa.com/x");
});

Deno.test("commissionTrackedUrl: a third-party redirect is untouched, a direct store link goes through the door", () => {
  const env = (n: string) => n === "AMAZON_ASSOCIATE_TAG_AE" ? "mine-ae" : undefined;
  for (const r of ["https://t.dcm.example/aff_c?offer_id=1", "https://t.dcm.example/r?u=https%3A%2F%2Fwww.shein.com%2Fx"]) {
    assertEquals(commissionTrackedUrl(r, { env }), r);
  }
  assertEquals(commissionTrackedUrl("https://www.amazon.ae/x?tag=other-21", { env }), "https://www.amazon.ae/x?tag=mine-ae");
  assertEquals(commissionTrackedUrl("https://ar.shein.com/p-1.html", { env }), null);
});

// ── لينك منتج SHEIN (تجربة مقفولة، ZAD_SHEIN_PRODUCT_PARAMS) ───────────────────────────────────────────
const PAGE = "https://m.shein.com/us/Floral-Dress-p-12345-cat-1727.html";
const on = (extra: Record<string, string> = {}) => (k: string) => ({ ZAD_SHEIN_PRODUCT_PARAMS: "1", SHEIN_AFFILIATE_ID: "1234567890", ...extra })[k];

Deno.test("shein product links: off by default, whatever else is set", () => {
  assertEquals(sheinProductCommissionUrl(PAGE, noEnv), null);
  assertEquals(sheinProductCommissionUrl(PAGE, (k) => k === "SHEIN_AFFILIATE_ID" ? "1234567890" : undefined), null);
  assertEquals(sheinProductCommissionUrl(PAGE, on({ ZAD_SHEIN_PRODUCT_PARAMS: "0" })), null);
});

Deno.test("shein product links: on, the page takes exactly the three parameters", () => {
  const url = sheinProductCommissionUrl(`${PAGE}?utm=1#x`, on());
  assertEquals(url, `${PAGE}?ad_type=KOC&campaign=goods&koc_id=1234567890`);
  assertEquals(isSheinProductCommissionUrl(url), true);
});

Deno.test("shein product links: no id, a bad id or a bad page gives nothing", () => {
  assertEquals(sheinProductCommissionUrl(PAGE, on({ SHEIN_AFFILIATE_ID: "" })), null);
  assertEquals(sheinProductCommissionUrl(PAGE, on({ SHEIN_AFFILIATE_ID: "12 3" })), null);
  for (const bad of [
    "http://m.shein.com/us/x-p-1.html", "https://evil.example/x-p-1.html", "https://shein.com.evil.example/x-p-1.html",
    "https://user:pw@m.shein.com/x-p-1.html", "https://m.shein.com:8443/x-p-1.html", "https://m.shein.com/us/search?q=dress", "",
  ]) assertEquals(sheinProductCommissionUrl(bad, on()), null, bad);
  assertEquals(sheinProductPage("https://onelink.shein.com/60/abc"), null);
});

Deno.test("shein product links: the validator takes only that exact shape", () => {
  const ok = `${PAGE}?ad_type=KOC&campaign=goods&koc_id=1234567890`;
  assertEquals(isSheinProductCommissionUrl(ok), true);
  for (const bad of [
    PAGE, `${PAGE}?ad_type=KOC&campaign=goods`, `${ok}&koc_id=1234567891`, `${ok}&x=1`, `${ok}#top`,
    `${PAGE}?ad_type=KOC&campaign=goods&koc_id=abc`, `${PAGE}?ad_type=OTHER&campaign=goods&koc_id=1234567890`,
    ok.replace("https://", "http://"), ok.replace("m.shein.com", "m.shein.com.evil.example"), ok.replace("https://", "https://u:p@"),
  ]) assertEquals(isSheinProductCommissionUrl(bad), false, bad);
});

Deno.test("shein product links: the dashboard link is still the one chat text lets through", () => {
  const own = `${PAGE}?ad_type=KOC&campaign=goods&koc_id=1234567890`;
  assertEquals(commissionUrl(own, { env: on() }), null);
  assertEquals(commissionUrl(ONE, { env: on(), allowedShein: [ONE] }), ONE);
});

Deno.test("a customer in a country with no Amazon store never lands on amazon.sa", () => {
  for (const country of ["AE", "KW", "QA", "BH", "OM", "JO"]) {
    assertEquals(commissionAmazonUrl("https://www.amazon.sa/s?k=rice", { country, env: noEnv }), null, country);
    assertEquals(commissionAmazonUrl("https://amzn.to/abc", { country, env: noEnv, term: "rice" }), null, country);
  }
  // their own store's page is left as it is, untagged
  assertEquals(
    commissionAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH?tag=x", { country: "AE", env: noEnv }),
    "https://www.amazon.ae/dp/B0CHX3QBCH",
  );
  // Egypt and Saudi Arabia as before
  assertEquals(
    commissionAmazonUrl("https://amzn.to/abc", { country: "SA", env: noEnv, term: "rice" })?.startsWith("https://www.amazon.sa/s?k=rice"),
    true,
  );
});

Deno.test("a search word the model garbled is dropped, the good words and the tag stay", () => {
  const broken = `https://www.amazon.eg/s?${new URLSearchParams({ k: "alpha \uFFFD% beta" })}`;
  assertEquals(commissionAmazonUrl(broken, { country: "EG", env: noEnv }), "https://www.amazon.eg/s?k=alpha+beta&tag=zad04-21");
});

Deno.test("when every search word is garbled the asked term is used", () => {
  const broken = `https://www.amazon.eg/s?${new URLSearchParams({ k: "\uFFFD%" })}`;
  assertEquals(commissionAmazonUrl(broken, { country: "EG", env: noEnv, term: "rice" }), "https://www.amazon.eg/s?k=rice&tag=zad04-21");
});

Deno.test("a healthy Arabic search keeps its term and tag", () => {
  const ok = `https://www.amazon.eg/s?${new URLSearchParams({ k: "زيت زيتون", tag: "x-20" })}`;
  const out = commissionAmazonUrl(ok, { country: "EG", env: noEnv });
  assertEquals(new URL(out!).searchParams.get("k"), "زيت زيتون");
  assertEquals(new URL(out!).searchParams.get("tag"), "zad04-21");
});
