import { assertEquals } from "jsr:@std/assert@1";
import { crowdLine, familyNotes, type FamRow, roleOf, routeNotes } from "./familyAwareWiring.ts";

const base = { family_id: "f", user_id: null, role: "member", member_kind: null, birth_year: null, balance: 100, daily_limit: null };
const mom: FamRow = { ...base, id: "m", user_id: "u1", role: "parent", alias: "ماما" };
const dad: FamRow = { ...base, id: "d", user_id: "u2", role: "parent", alias: "بابا" };
const kid: FamRow = { ...base, id: "k", alias: "سلمى", birth_year: 2020, balance: 5, daily_limit: 20 };

Deno.test("roleOf: kind, birth year, parent role", () => {
  assertEquals(roleOf(kid, 2026), "child");
  assertEquals(roleOf({ ...kid, birth_year: 2012 }, 2026), "teen");
  assertEquals(roleOf(mom, 2026), "parent");
  assertEquals(roleOf({ ...base, id: "x", alias: "x", member_kind: "teen" }, 2026), "teen");
  assertEquals(roleOf({ ...base, id: "x", alias: "x" }, 2026), "adult");
});
Deno.test("child notes go to both parents, not the child; medical appointment is dropped", () => {
  const n = familyNotes([mom, dad, kid], [{ for_person: "سلمى", kind: "medical" }, { for_person: "سلمى", kind: "family" }], 2026);
  assertEquals(n.length, 2);
  const r = routeNotes([mom, dad, kid], n, 2026);
  assertEquals([...r.keys()].sort(), ["d", "m"]);
  assertEquals(r.get("m")!.length, 2);
  assertEquals(familyNotes([mom, dad, kid], [{ for_person: "سلمى", kind: "medical" }], 2026).length, 1);
});
Deno.test("adult notes are never made", () => assertEquals(familyNotes([{ ...mom, daily_limit: 50, balance: 1 }, dad], [], 2026), []));
Deno.test("crowd line only when notably higher; no ids in the text", () => {
  const p = [{ key: "لبن", households: 4, median: 40, p25: 38, p75: 42 }];
  assertEquals(crowdLine([{ item_name: "لبن", price: 44 }], p), null);
  const l = crowdLine([{ item_name: "لبن", price: 60 }], p)!;
  assertEquals(l.text, "بيوت زيك في مدينتك بتشتري لبن بحوالي ٤٠.");
  assertEquals(crowdLine([], p), null);
});
