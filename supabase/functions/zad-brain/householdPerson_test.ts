import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { householdPersonPayload, householdPersonProblem, householdPersonSummary } from "./householdPerson.ts";
import { CHILD_BLOCKED_TOOLS, CONFIRM_REQUIRED_TOOLS, freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";
import { IMMEDIATE_TOOLS } from "./immediateWrite.ts";
import { intentToolHints } from "./specialists.ts";
import { proposalVerb } from "./proposalStop.ts";
import { CHAT_TOOLS } from "./chatTools.ts";

const full = { name: " يوسف ", relation: "son", age: 7 };

Deno.test("a person needs name, relation and age or birth year: nothing is guessed", () => {
  assertEquals(householdPersonProblem(full, 2026), null);
  assertEquals(householdPersonProblem({ name: "أمينة", relation: "mother", birth_year: 1955 }, 2026), null);
  for (const bad of [
    { relation: "son", age: 7 }, { name: "يوسف", age: 7 }, { name: "يوسف", relation: "cousin", age: 7 },
    { name: "يوسف", relation: "son" }, { name: "يوسف", relation: "son", age: 130 },
    { name: "يوسف", relation: "son", birth_year: 2030 },
  ]) assert(householdPersonProblem(bad, 2026) !== null, JSON.stringify(bad));
});

Deno.test("the card shows everything that will be written", () => {
  assertStringIncludes(householdPersonSummary(full), "يوسف — ابن، العمر 7");
  assertEquals(householdPersonPayload(full), { name: "يوسف", relation: "son", age: 7 });
  assertEquals(householdPersonPayload({ ...full, birth_year: 2019 }), { name: "يوسف", relation: "son", birth_year: 2019 });
});

Deno.test("add_household_person only ever writes after the customer's yes, never for a child", async () => {
  assert(CONFIRM_REQUIRED_TOOLS.includes("add_household_person"));
  assert(!IMMEDIATE_TOOLS.has("add_household_person"));
  assert(CHILD_BLOCKED_TOOLS.includes("add_household_person"));
  assert(MUTATING_TOOLS.includes("add_household_person"));
  assert(CHAT_TOOLS.some((t) => t.name === "add_household_person"));
  assertEquals(proposalVerb("add_household_person"), "أضيفه");
  assert((await validateTool("add_household_person", full, {}, freshContext("u"))).ok);
  assert(!(await validateTool("add_household_person", { name: "يوسف", relation: "son" }, {}, freshContext("u"))).ok);
  assert(!(await validateTool("add_household_person", full, { family: { mine: { role: "child" } } }, freshContext("u"))).ok);
});

Deno.test("the tool is offered when the customer talks about who lives with them", () => {
  for (const m of ["ابني يوسف عنده ٧ سنين", "بنتي سلمى 4 سنين", "ضيف امي لأفراد البيت", "مراتي اسمها منى"]) {
    assert(intentToolHints(m).includes("add_household_person"), m);
  }
  assert(!intentToolHints("صرفت ٥٠ قهوة").includes("add_household_person"));
});
