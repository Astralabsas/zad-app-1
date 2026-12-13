import { assert, assertEquals, assertStringIncludes } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { UNATTENDED_REFUSED_TOOLS, unattendedRefusal } from "./validators.ts";

Deno.test("an unattended run cannot merge (delete) an expense (plan 1.5, R8)", () => {
  assert(UNATTENDED_REFUSED_TOOLS.includes("merge_duplicate_expense"));
  const r = unattendedRefusal("merge_duplicate_expense");
  assert(r !== null);
  assert(r!.startsWith("مرفوض:"), "counted as a rejection by the run loop");
  assertStringIncludes(r!, "emit_insight");
});

Deno.test("other analyst tools still run", () => {
  for (const t of ["emit_insight", "remember", "set_transaction_category", "add_shopping_item"]) {
    assertEquals(unattendedRefusal(t), null, t);
  }
});
