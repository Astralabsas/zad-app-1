import { assert, assertEquals } from "jsr:@std/assert@1";
import { carePromptBlock, CARE_PLANS, checkDef, dueChecks, careNudge } from "./carePlans.ts";
import { guardGlucose } from "./or/glucoseGuard.ts";

const TODAY = "2026-12-13";

Deno.test("never recorded counts as due", () => {
  const d = dueChecks(["diabetes"], [], TODAY);
  assertEquals(d.length, 5);
  assert(d.every((i) => i.daysSince === null));
});

Deno.test("done recently is not due, old is", () => {
  const rows = [{ check_key: "hba1c", last_done: "2026-12-01" }, { check_key: "eye", last_done: "2025-01-01" }];
  const keys = dueChecks(["diabetes"], rows, TODAY).map((i) => i.key);
  assert(!keys.includes("hba1c"));
  assertEquals(keys[0], "eye");
});

Deno.test("exactly every_days later is due", () => {
  assertEquals(dueChecks(["thyroid"], [{ check_key: "tsh", last_done: "2026-06-16" }], TODAY).length, 1);
  assertEquals(dueChecks(["thyroid"], [{ check_key: "tsh", last_done: "2026-06-17" }], TODAY).length, 0);
});

Deno.test("shared key (lipids) appears once; pregnancy and unknown conditions give nothing", () => {
  assertEquals(dueChecks(["diabetes", "cholesterol"], [], TODAY).filter((i) => i.key === "lipids").length, 1);
  assertEquals(dueChecks(["pregnancy", "nope"], [], TODAY), []);
  assertEquals(carePromptBlock(["nope"], [], TODAY), "");
});

Deno.test("checkDef knows catalogue keys only", () => {
  assertEquals(checkDef("hba1c")?.def.everyDays, 90);
  assertEquals(checkDef("made_up"), null);
});

Deno.test("prompt block is short, framed for the doctor, and carries no doses or targets", () => {
  const b = carePromptBlock(["diabetes", "hypertension"], [], TODAY);
  assert(b.includes("اسأل دكتورك") && b.includes("آخر تراكمي"));
  assert(b.length < 900, String(b.length));
  assert(!/mg|mmol|وحدات/.test(b));
});

Deno.test("every catalogue line is a pointer to the doctor and survives the glucose guard", () => {
  for (const list of Object.values(CARE_PLANS)) {
    for (const d of list) {
      assert(d.line.includes("اسأل دكتورك"), d.key);
      assertEquals(guardGlucose(d.line, d.line, true).text, d.line, d.key);
    }
  }
  assertEquals(careNudge([]), null);
});

Deno.test("guard still strips doses next to care talk", () => {
  const out = guardGlucose("اسأل دكتورك عن التراكمي. خد ١٠ وحدات أنسولين قبل الأكل.", "", true).text;
  assert(!out.includes("وحدات"));
});
