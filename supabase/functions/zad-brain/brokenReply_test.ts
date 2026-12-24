import { assert, assertEquals } from "jsr:@std/assert";
import { BROKEN_REPLY_FALLBACK, brokenReplyFallback, isBrokenReply } from "./brokenReply.ts";

Deno.test("broken replies are caught", () => {
  for (const t of [
    "...\n...\n…\n?\n...\nتمام، تحب أساعدك في إيه؟",
    "Looks like something went wrong. Let's respond properly.\nتمام، قولّي محتاج إيه.",
    "Probably...\nOkay\nتمام.",
    "Sorry…\nTabii, yardımcı olayım.",
    "عندك ?  **?** في البيت",
  ]) assert(isBrokenReply(t), t);
});

Deno.test("normal replies are left alone", () => {
  for (const t of [
    "عندك:\n- لبن\n- عيش\n- جبنة",
    "ثواني...\n...\nتمام، لقيتها.",
    "Okay\nSorry, I could not find it.",
    "ده الرابط: https://example.com/item?id=1\nOK Google Home Mini متاح",
    "| الصنف | الكمية |\n|---|---|\n| رز | ٢ |\n---\n---\n---\n---",
    "",
  ]) assertEquals(isBrokenReply(t), false, t);
});

Deno.test("fallback says what was done", () => {
  assertEquals(brokenReplyFallback([]), BROKEN_REPLY_FALLBACK);
  assert(brokenReplyFallback(["ضفت لبن"]).includes("ضفت لبن"));
});
