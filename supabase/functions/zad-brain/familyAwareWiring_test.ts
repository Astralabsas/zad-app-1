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

Deno.test("4.25: the accepted responsible gets the child's note instead of every parent", () => {
  const ms = [
    { id: "p1", family_id: "f", user_id: "u1", role: "admin", alias: "بابا", member_kind: null, birth_year: 1985, balance: null, daily_limit: null },
    { id: "p2", family_id: "f", user_id: "u2", role: "admin", alias: "ماما", member_kind: null, birth_year: 1988, balance: null, daily_limit: null },
    { id: "k1", family_id: "f", user_id: null, role: "child", alias: "سارة", member_kind: "child", birth_year: 2018, balance: 5, daily_limit: 20 },
  ];
  const notes = familyNotes(ms, [], 2026);
  assertEquals([...routeNotes(ms, notes, 2026).keys()].sort(), ["p1", "p2"]);
  assertEquals([...routeNotes(ms, notes, 2026, new Map([["سارة", "u2"]])).keys()], ["p2"]);
});

Deno.test("doctor/clinic/private appointments for children are filtered out like medical", () => {
  const n = familyNotes(
    [mom, dad, kid],
    [
      { for_person: "سلمى", kind: "doctor" },
      { for_person: "سلمى", kind: "clinic" },
      { for_person: "سلمى", kind: "private" },
    ],
    2026,
  );
  // Only the low-balance note remains; no schedule note leaks private/health appointments.
  assertEquals(n.length, 1);
  assertEquals(n[0].note.kind, "money");
});
