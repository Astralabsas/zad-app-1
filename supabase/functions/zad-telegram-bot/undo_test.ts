// F4: زرار «ارجع فيه» في تليجرام.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { parseSpendCallback, parseToolCallback, undoReply, undoRows } from "./telegram.ts";
import { parseUndoCallback } from "../_shared/or/undoPolicy.ts";

const A = "11111111-2222-3333-4444-555555555555";
const B = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";

Deno.test("one button per write that can be undone, and nothing for the rest", () => {
  assertEquals(undoRows([{ summary: "x" }, { summary: "y", undo_id: "nope" }]), []);
  const one = undoRows([{ summary: "اتسجلت المعاملة", undo_id: A }]);
  assertEquals(one.length, 1);
  assertEquals(parseUndoCallback(one[0][0].callback_data!), { actionId: A });
  const two = undoRows([{ summary: "أ", undo_id: A }, { summary: "بدون" }, { summary: "ب", undo_id: B }]);
  assertEquals(two.length, 2);
  assert(two[1][0].text.includes("(2)"));
  // مافيش parser تاني بياكل الزرار.
  assertEquals(parseSpendCallback(one[0][0].callback_data!), null);
  assertEquals(parseToolCallback(one[0][0].callback_data!), null);
});

Deno.test("the reply claims the undo only when it happened", () => {
  assert(undoReply({ ok: true }).includes("رجّعت"));
  for (const r of [null, { ok: false, error: "newer_action_exists" }, { ok: false, error: "already_undone" }, { ok: false, error: "x" }]) {
    assert(!undoReply(r).includes("تمام، رجّعت"), JSON.stringify(r));
  }
});
