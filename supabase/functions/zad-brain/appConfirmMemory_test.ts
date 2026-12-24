import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { recordAppConfirm } from "./sharedConversation.ts";

function fakeSb() {
  const rows: Array<{ role: string; text: string }> = [];
  const sb = { from: () => ({ insert: (r: { role: string; text: string }) => (rows.push(r), Promise.resolve({ error: null })) }) };
  // deno-lint-ignore no-explicit-any
  return { sb: sb as any, rows };
}

Deno.test("a confirm in the app is remembered as a button press and its result, refused ones too", async () => {
  for (const source of ["confirm", "voice", undefined]) {
    for (const summary of ["اتسجّل 50", "مرفوض: المبلغ غلط"]) {
      const { sb, rows } = fakeSb();
      await recordAppConfirm(sb, "u1", source, summary);
      assertEquals(rows.map((r) => [r.role, r.text]), [["user", "[داس على زرار «تأكيد»]"], ["assistant", summary]]);
    }
  }
});

Deno.test("a Telegram confirm is left to the bot, so it is not written twice", async () => {
  const { sb, rows } = fakeSb();
  await recordAppConfirm(sb, "u1", "telegram", "اتسجّل 50");
  assertEquals(rows, []);
});
