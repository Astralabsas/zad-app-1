import { assertEquals } from "jsr:@std/assert@1";
import { commissionAmazonUrl, commissionTrackedUrl, commissionUrl, isOwnerAmazonUrl, sanitizeCommerceText } from "./commissionLinks.ts";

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
    commissionAmazonUrl("https://www.amazon.ae/dp/B0CHX3QBCH", { country: "AE", env: noEnv }),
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
