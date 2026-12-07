// بند ٢١: «لأ» على اقتراح بتتفتكر بين المحادثات.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { declinedNow, dropRepeatSearchOffer, loadDeclined, loadOffered, offeredIn, rememberDeclined, rememberShown, shownInFinalReply } from "./chatShop.ts";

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

// بند ٢١ (مرة وبعدين اسكت): العرض اللي اتعرض مرة يتفتكر بين المحادثات، ومايتعرضش تاني.
Deno.test("an offer shown once is dropped in a new conversation, and survives a round trip", async () => {
  // deno-lint-ignore no-explicit-any
  const rows: Array<{ scope: string; note: string }> = [];
  const sb = {
    rpc: (_: string, a: { p_note: string; p_scope: string }) => {
      rows.push({ scope: a.p_scope, note: a.p_note });
      return Promise.resolve({ error: null });
    },
    from: () => {
      const q = { select: () => q, eq: () => q, is: () => q, limit: () => Promise.resolve({ data: rows.map((r) => ({ note: r.note })) }) };
      return q;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
  assertEquals([...await loadOffered(sb, "u")], []);
  await rememberShown(sb, "u", ["outing"]);
  const offered = await loadOffered(sb, "u");
  assertEquals([...offered], ["outing"]);
  // محادثة جديدة: مفيش ردود قبلها، بس العرض لسه ماينعرضش.
  assertEquals(dropRepeatSearchOffer(`تمام. ${offer}`, "", offered), "تمام.");
  // والعرض التاني (بحث) ماتأثرش.
  assertEquals(dropRepeatSearchOffer("تمام. تحب أدوّرلك على سعره؟", "", offered), "تمام. تحب أدوّرلك على سعره؟");
  // «لأ» متسجلة بتفضل تتقرا جنب «اتعرض».
  await rememberDeclined(sb, "u", ["search"]);
  assertEquals([...await loadOffered(sb, "u")].sort(), ["outing", "search"]);
});

// بند ٢١ (إصلاح): «اتعرض» بيتسجل بس للعرض اللي في الرد النهائي. عرض اتشال بعد كده (مثلاً linksForChat) ماينحسبش.
Deno.test("an offer dropped from the final reply is not marked shown", () => {
  assertEquals(shownInFinalReply(`تمام. ${offer}`, new Set()), ["outing"]);
  assertEquals(shownInFinalReply("تمام.", new Set()), []);
  assertEquals(shownInFinalReply(`تمام. ${offer}`, new Set(["outing"])), []);
});
