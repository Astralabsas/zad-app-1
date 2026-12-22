import { assertEquals } from "jsr:@std/assert@1";
import { inferRelation, kinRelation, type KinCandidate, resolveKin } from "./kinship.ts";

Deno.test("kinRelation: Egyptian and Gulf words", () => {
  for (const [w, r] of [
    ["ماما", "mother"], ["أمي", "mother"], ["امي", "mother"], ["يمه", "mother"], ["الوالدة", "mother"],
    ["بابا", "father"], ["أبويا", "father"], ["يبه", "father"], ["اخويا", "brother"], ["أخوي", "brother"],
    ["أختي", "sister"], ["ابني", "son"], ["ولدي", "son"], ["بنتي", "daughter"], ["مراتي", "wife"], ["حرمتي", "wife"],
    ["جوزي", "husband"], ["زوجي", "husband"], ["تيتا", "grandmother"], ["ستي", "grandmother"], ["جدو", "grandfather"],
    ["خالي", "uncle"], ["عمتي", "aunt"],
  ] as const) assertEquals(kinRelation(w), r, w);
  assertEquals(kinRelation("أحمد"), null);
});

Deno.test("inferRelation: relative to the speaker", () => {
  assertEquals(inferRelation("son", "mother"), "mother");
  assertEquals(inferRelation("daughter", "father"), "father");
  assertEquals(inferRelation("father", "son"), "son");
  assertEquals(inferRelation("mother", "daughter"), "daughter");
  assertEquals(inferRelation("son", "son"), "brother");
  assertEquals(inferRelation("son", "daughter"), "sister");
  assertEquals(inferRelation("daughter", "son"), "brother");
  assertEquals(inferRelation("husband", "wife"), "wife");
  assertEquals(inferRelation("wife", "husband"), "husband");
  // the household's mother is the husband's wife, not his mother
  assertEquals(inferRelation("father", "mother"), "wife");
  assertEquals(inferRelation("father", "father"), null);
  assertEquals(inferRelation("son", null), null);
});

const c = (userId: string, name: string, householdRole: string | null, relation: string | null = null): KinCandidate =>
  ({ userId, name, householdRole, relation });

Deno.test("resolveKin: brother resolves for a son speaker, ambiguous with two", () => {
  const one = resolveKin("أخويا", [c("1", "خالد", "son"), c("2", "سارة", "mother")], "son");
  assertEquals(one.kind === "ok" && one.candidate.userId, "1");
  const two = resolveKin("اخويا", [c("1", "خالد", "son"), c("2", "يوسف", "son")], "son");
  assertEquals(two.kind === "ambiguous" && two.candidates.length, 2);
});

Deno.test("resolveKin: son of a father with two sons is ambiguous, never guessed", () => {
  assertEquals(resolveKin("ابني", [c("1", "خالد", "son"), c("2", "يوسف", "son")], "father").kind, "ambiguous");
});

Deno.test("resolveKin: name beats relation", () => {
  const r = resolveKin("يوسف", [c("1", "خالد", "son", "brother"), c("2", "يوسف", "son")], "son");
  assertEquals(r.kind === "ok" && r.candidate.userId, "2");
});

Deno.test("resolveKin: saved relation wins over inference and breaks the tie", () => {
  const cands = [c("1", "خالد", "son"), c("2", "يوسف", "son", "brother")];
  const r = resolveKin("أخويا", cands, "son");
  assertEquals(r.kind === "ok" && r.candidate.userId, "2");
  // the one with a different saved relation is not inferred as brother
  const r2 = resolveKin("أخويا", [c("1", "خالد", "son", "cousin")], "son");
  assertEquals(r2.kind, "none");
});

Deno.test("resolveKin: label match, unknown speaker falls back to absolute roles, unknown hint is none", () => {
  const r = resolveKin("أبو يوسف", [{ ...c("1", "خالد", "son"), label: "أبو يوسف" }], "mother");
  assertEquals(r.kind === "ok" && r.candidate.userId, "1");
  const m = resolveKin("ماما", [c("1", "", "mother")], null);
  assertEquals(m.kind, "ok");
  assertEquals(resolveKin("خالد", [c("1", "سارة", "mother")], null).kind, "none");
  assertEquals(resolveKin("", [c("1", "سارة", "mother")], null).kind, "none");
});

Deno.test("resolveKin: «مراتي»/«جوزي» reach the one member who joined as spouse", () => {
  const cands = [c("1", "QA-Mom", "spouse"), c("2", "QA-Kid", null)];
  const w = resolveKin("مراتي", cands, null);
  assertEquals(w.kind === "ok" && w.candidate.userId, "1");
  assertEquals(resolveKin("جوزي", cands, "wife").kind === "ok", true);
  // two spouses: never guess
  assertEquals(resolveKin("مراتي", [c("1", "أ", "spouse"), c("3", "ب", "spouse")], null).kind, "ambiguous");
  // a saved different relation wins over the spouse kind
  assertEquals(resolveKin("مراتي", [{ ...c("1", "أ", "spouse"), relation: "sister" }], null).kind, "none");
  // not a spouse word
  assertEquals(resolveKin("ماما", cands, null).kind, "none");
});
