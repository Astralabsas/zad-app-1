// البندين ٢٠ و٢١: السينما والخروجات والمطاعم والسفر.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { dropRepeatSearchOffer } from "./chatShop.ts";
import { describeOutings, outingHabit, outingKind, outingQuery } from "./outings.ts";
import { intentToolHints } from "./specialists.ts";

Deno.test("the request is read as an outing only when it starts as one", () => {
  assertEquals(outingKind("", "السينما"), "cinema");
  assertEquals(outingKind("", "عروض السينما"), "cinema");
  assertEquals(outingKind("", "مطاعم"), "restaurant");
  assertEquals(outingKind("", "خروجة"), "outing");
  assertEquals(outingKind("", "سفرية"), "travel");
  assertEquals(outingKind("", "شنطة سفر"), null);
  assertEquals(outingKind("", "زيت"), null);
  assertEquals(outingKind("كيتا", "مطاعم"), null);
});

Deno.test("asking for an outing hints find_deals", () => {
  for (const m of ["عروض السينما", "اقترحلي خروجة", "رشحلنا مطعم", "نخرج فين النهارده", "عايز اسافر"]) {
    assert(intentToolHints(m).includes("find_deals"), m);
  }
  assert(!intentToolHints("صرفت 200 في المطعم").includes("find_deals"));
});

Deno.test("the habit comes from restaurant and entertainment spending only", () => {
  const row = (amount: number, category: string, merchant: string) => ({ amount, currency: "EGP", category, merchant_name: merchant });
  const habit = outingHabit([
    row(200, "المطاعم", "أبو طارق"), row(300, "المطاعم", "أبو طارق"), row(250, "المطاعم", "أبو طارق"), row(900, "البقالة", "كارفور"),
  ]) ?? "";
  assertStringIncludes(habit, "3 مرة");
  assertStringIncludes(habit, "250 EGP");
  assertStringIncludes(habit, "أبو طارق");
  assertEquals(outingHabit([row(900, "البقالة", "كارفور")]), null);
});

Deno.test("only real results with their link; SHEIN without commission is dropped; nothing found is said", () => {
  const text = describeOutings("cinema", "EG", null, [
    { title: "سينما مول", url: "https://example.com/offers", snippet: "تذكرتين" },
    { title: "shein", url: "https://ar.shein.com/x", snippet: "" },
    { title: "bad", url: "javascript:x", snippet: "" },
  ]);
  assertStringIncludes(text, "https://example.com/offers");
  assert(!text.includes("shein.com") && !text.includes("javascript:"));
  assertStringIncludes(text, "ممنوع تألّف");
  assertStringIncludes(describeOutings("travel", "EG", null, []), "البحث مارجّعش نتايج");
  assertEquals(outingQuery("cinema", "TR", "Ankara").country, "TR");
});

Deno.test("an outing is offered once in a conversation, apart from the search offer", () => {
  const reply = "تمام. تحب أرشحلك خروجة؟";
  assertEquals(dropRepeatSearchOffer(reply, "تحب أدورلك على خلاط؟"), reply);
  assertEquals(dropRepeatSearchOffer(reply, "تحب أقترح عليك مطعم؟"), "تمام.");
});
