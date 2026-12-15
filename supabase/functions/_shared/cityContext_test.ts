import { assertEquals } from "jsr:@std/assert@1";
import { cityContext, type Place, type CityState } from "./cityContext.ts";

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

Deno.test("Arabic 'al' prefix and case/space insensitive compare", () => {
  // Home: "القاهرة" (Al-Qahira), Now: "قاهرة" (Qahira) -> should be home
  const home1: Place = { city: "القاهرة", country: "EG" };
  const now1: Place = { city: "قاهرة", country: "EG" };
  const r1 = cityContext(home1, now1, null);
  assertEquals(r1.status, "home");

  // Home: "  CAIRO  ", Now: "cairo" -> should be home
  const home2: Place = { city: "  CAIRO  ", country: "EG" };
  const now2: Place = { city: "cairo", country: "EG" };
  const r2 = cityContext(home2, now2, null);
  assertEquals(r2.status, "home");

  // Home: "القاهرة", Now: "القاهرة " -> should be home
  const home3: Place = { city: "القاهرة", country: "EG" };
  const now3: Place = { city: "القاهرة ", country: "EG" };
  const r3 = cityContext(home3, now3, null);
  assertEquals(r3.status, "home");
});

Deno.test("changed is false when previous is null or same", () => {
  const home: Place = { city: "Cairo", country: "EG" };
  const now: Place = { city: "Cairo", country: "EG" };

  // previous is null
  const r1 = cityContext(home, now, null);
  assertEquals(r1.status, "home");
  assertEquals(r1.changed, false);
  assertEquals(r1.line, null);

  // previous is same as status
  const r2 = cityContext(home, now, "home");
  assertEquals(r2.status, "home");
  assertEquals(r2.changed, false);
  assertEquals(r2.line, null);
});

Deno.test("line text for each status when changed", () => {
  const home: Place = { city: "Cairo", country: "EG" };

  // Home
  const nowHome: Place = { city: "Cairo", country: "EG" };
  const rHome = cityContext(home, nowHome, "abroad");
  assertEquals(rHome.line, "حمد لله على السلامة.");

  // Domestic
  const nowDom: Place = { city: "Alexandria", country: "EG" };
  const rDom = cityContext(home, nowDom, "home");
  assertEquals(rDom.line, "أهلاً بيك في Alexandria. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟");

  // Abroad
  const nowAbroad: Place = { city: "Dubai", country: "AE" };
  const rAbroad = cityContext(home, nowAbroad, "home");
  assertEquals(rAbroad.line, "أهلاً بيك في Dubai. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟");

  // Unknown (line should be null even if changed, but status is unknown)
  // To get unknown with changed=true, we need previous to be non-null and different from "unknown"
  const rUnknown = cityContext(null, null, "home");
  assertEquals(rUnknown.status, "unknown");
  assertEquals(rUnknown.changed, true);
  assertEquals(rUnknown.line, null);
});
