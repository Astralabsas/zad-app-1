// بند ٢١: «لأ» على اقتراح بتتفتكر بين المحادثات.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { declinedNow, dropRepeatSearchOffer, loadDeclined, offeredIn, rememberDeclined } from "./chatShop.ts";

const offer = "تحب أرشحلك خروجة؟";

Deno.test("only a plain no to an offer in the last reply counts", () => {
  assertEquals(declinedNow("لأ شكرا", offer), ["outing"]);
  assertEquals(declinedNow("لا.", "تحب أدورلك على خلاط؟"), ["search"]);
  assertEquals(declinedNow("مش عايز", offer), ["outing"]);
  assertEquals(declinedNow("لا، عايز خلاط", offer), []);
  assertEquals(declinedNow("مش دلوقتي", offer), []);
  assertEquals(declinedNow("لأ", "صرفت كام النهارده؟"), []);
});

Deno.test("a stored no mutes that offer in a new conversation, not the other one", () => {
  assertEquals(dropRepeatSearchOffer(`تمام. ${offer}`, "", new Set(["outing"])), "تمام.");
  assertEquals(dropRepeatSearchOffer("تمام. تحب أدورلك على سعره؟", "", new Set(["outing"])), "تمام. تحب أدورلك على سعره؟");
  assert(offeredIn("تمام").length === 0);
});

Deno.test("what is written is what is read back", async () => {
  const rows: Array<{ note: string }> = [];
  const sb = {
    rpc: (_: string, a: { p_note: string }) => {
      rows.push({ note: a.p_note });
      return Promise.resolve({ error: null });
    },
    from: () => {
      const q = { select: () => q, eq: () => q, is: () => q, limit: () => Promise.resolve({ data: rows }) };
      return q;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
  await rememberDeclined(sb, "u", ["outing"]);
  assertEquals([...await loadDeclined(sb, "u")], ["outing"]);
});
