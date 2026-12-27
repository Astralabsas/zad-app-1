import { assertEquals } from "jsr:@std/assert@1";
import { cityContext, type Place, type CityState } from "./cityContext.ts";

function makePlace(city: string, country: string): Place {
  return { city, country };
}

Deno.test("cityContext cases", () => {
  // 1. both null -> unknown, changed false (previous null), line null
  {
    const result = cityContext(null, null, null);
    const expected: CityState = { status: "unknown", changed: false, line: null };
    assertEquals(result, expected);
  }

  // 2. home null, now present -> unknown, changed true if previous not unknown
  {
    const now = makePlace("Cairo", "EG");
    const result = cityContext(null, now, "home");
    const expected: CityState = { status: "unknown", changed: true, line: null };
    assertEquals(result, expected);
  }

  // 3. same city & country -> home, changed true, proper line
  {
    const home = makePlace("Cairo", "EG");
    const now = makePlace("Cairo", "EG");
    const result = cityContext(home, now, "abroad");
    const expected: CityState = {
      status: "home",
      changed: true,
      line: "حمد لله على السلامة.",
    };
    assertEquals(result, expected);
  }

  // 4. same country different city -> domestic_trip, changed true, line includes now.city
  {
    const home = makePlace("Cairo", "EG");
    const now = makePlace("Alexandria", "EG");
    const result = cityContext(home, now, "home");
    const expected: CityState = {
      status: "domestic_trip",
      changed: true,
      line: "أهلاً بيك في Alexandria. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟",
    };
    assertEquals(result, expected);
  }

  // 5. different country -> abroad, changed true, line includes now.city
  {
    const home = makePlace("Cairo", "EG");
    const now = makePlace("Riyadh", "SA");
    const result = cityContext(home, now, "domestic_trip");
    const expected: CityState = {
      status: "abroad",
      changed: true,
      line: "أهلاً بيك في Riyadh. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟",
    };
    assertEquals(result, expected);
  }

  // 6. Arabic "ال" prefix and case/space insensitivity
  {
    const home = makePlace("   القاهرة  ", "eg");
    const now = makePlace("القاهرة", "EG");
    const result = cityContext(home, now, "abroad");
    const expected: CityState = {
      status: "home",
      changed: true,
      line: "حمد لله على السلامة.",
    };
    assertEquals(result, expected);
  }

  // 7. changed flag false when previous equals current
  {
    const home = makePlace("Cairo", "EG");
    const now = makePlace("Cairo", "EG");
    const result = cityContext(home, now, "home");
    const expected: CityState = {
      status: "home",
      changed: false,
      line: null, // no line because not changed
    };
    assertEquals(result, expected);
  }

  // 8. changed flag false when previous null (even if status different)
  {
    const home = makePlace("Cairo", "EG");
    const now = makePlace("Alexandria", "EG");
    const result = cityContext(home, now, null);
    const expected: CityState = {
      status: "domestic_trip",
      changed: false,
      line: null,
    };
    assertEquals(result, expected);
  }
});
