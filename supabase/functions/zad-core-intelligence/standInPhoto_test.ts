import { assertEquals } from "jsr:@std/assert@1";
import { pexelsStandIn, standInTerm } from "./standInPhoto.ts";

Deno.test("Arabic product words become English searches; an unknown Arabic word gets no picture", () => {
  assertEquals(standInTerm("طقم مفارش سرير"), "bedding set");
  assertEquals(standInTerm("فستان صيفي"), "dress");
  assertEquals(standInTerm("Floral Dress"), "floral dress");
  assertEquals(standInTerm("حاجة غريبة"), null);
});

Deno.test("Pexels stand-in: the first https photo; a refusal or no key is no picture", async () => {
  const ok = (() => Promise.resolve(Response.json({ photos: [{ src: { medium: "https://images.pexels.com/a.jpg" } }] }))) as typeof fetch;
  assertEquals(await pexelsStandIn("ستاير", "k", ok), "https://images.pexels.com/a.jpg");
  assertEquals(await pexelsStandIn("ستاير", "", ok), null);
  const limited = (() => Promise.resolve(new Response("{}", { status: 429 }))) as typeof fetch;
  assertEquals(await pexelsStandIn("ستاير", "k", limited), null);
});
