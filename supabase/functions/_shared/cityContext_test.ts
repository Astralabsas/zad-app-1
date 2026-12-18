import { assertEquals } from "jsr:@std/assert@1";
import { cityContext, type Place } from "./cityContext.ts";

Deno.test("null inputs result in unknown", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Alex", country: "EG" };

  // home is null
  const r1 = cityContext(null, now, null);
  assertEquals(r1.status, "unknown");
  assertEquals(r1.changed, false);
  assertEquals(r1.line, null);

  // now is null
  const r2 = cityContext(home, null, null);
  assertEquals(r2.status, "unknown");
  assertEquals(r2.changed, false);
  assertEquals(r2.line, null);

  // both null
  const r3 = cityContext(null, null, null);
  assertEquals(r3.status, "unknown");
  assertEquals(r3.changed, false);
  assertEquals(r3.line, null);
});

Deno.test("home status", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Cairo", country: "EG" };

  const r = cityContext(home, now, "domestic_trip");
  assertEquals(r.status, "home");
  assertEquals(r.changed, true);
  assertEquals(r.line, "حمد لله على السلامة.");
});

Deno.test("domestic trip status", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Alexandria", country: "EG" };

  const r = cityContext(home, now, "home");
  assertEquals(r.status, "domestic_trip");
  assertEquals(r.changed, true);
  assertEquals(r.line, "أهلاً بيك في Alexandria. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟");
});

Deno.test("abroad status", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Riyadh", country: "SA" };

  const r = cityContext(home, now, "home");
  assertEquals(r.status, "abroad");
  assertEquals(r.changed, true);
  assertEquals(r.line, "أهلاً بيك في Riyadh. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟");
});

Deno.test("Arabic 'al' prefix, alef/teh-marbuta, and case/space insensitive compare", () => {
  const home1: Place = { city: "القاهرة", country: "EG" };
  const now1: Place = { city: "قاهرة", country: "EG" };
  assertEquals(cityContext(home1, now1, null).status, "home");

  const home2: Place = { city: "  CAIRO  ", country: "EG" };
  const now2: Place = { city: "cairo", country: "EG" };
  assertEquals(cityContext(home2, now2, null).status, "home");

  const home3: Place = { city: "القاهرة", country: "EG" };
  const now3: Place = { city: "القاهرة ", country: "EG" };
  assertEquals(cityContext(home3, now3, null).status, "home");

  const home4: Place = { city: "الإسكندرية", country: "EG" };
  const now4: Place = { city: "اسكندريه", country: "EG" };
  assertEquals(cityContext(home4, now4, null).status, "home");
});

Deno.test("changed is false when previous is null or same", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Cairo", country: "EG" };

  const r1 = cityContext(home, now, null);
  assertEquals(r1.status, "home");
  assertEquals(r1.changed, false);
  assertEquals(r1.line, null);

  const r2 = cityContext(home, now, "home");
  assertEquals(r2.status, "home");
  assertEquals(r2.changed, false);
  assertEquals(r2.line, null);
});

Deno.test("line text for each status when changed", () => {
  const home: Place = { city: "Cairo", country: "EG" };

  const rHome = cityContext(home, { city: "Cairo", country: "EG" }, "abroad");
  assertEquals(rHome.line, "حمد لله على السلامة.");

  const rDom = cityContext(home, { city: "Alexandria", country: "EG" }, "home");
  assertEquals(rDom.line, "أهلاً بيك في Alexandria. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟");

  const rAbroad = cityContext(home, { city: "Dubai", country: "AE" }, "home");
  assertEquals(rAbroad.line, "أهلاً بيك في Dubai. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟");

  const rUnknown = cityContext(null, null, "home");
  assertEquals(rUnknown.status, "unknown");
  assertEquals(rUnknown.changed, true);
  assertEquals(rUnknown.line, null);
});

Deno.test("empty city or country yields unknown even if both empty", () => {
  const r = cityContext({ city: "  ", country: "EG" }, { city: "", country: "EG" }, "home");
  assertEquals(r.status, "unknown");
  assertEquals(r.line, null);
});
