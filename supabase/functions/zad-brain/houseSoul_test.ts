import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildHouseStory, HOUSE_STORY_MAX, replyStyle, replyStyleLine, soulRules, stripClicheOpener } from "./houseSoul.ts";
import { buildChatSystemPrompt } from "./index.ts";

Deno.test("soul: log message is tiny, venting is calm, night is shorter", () => {
  assertEquals(replyStyle("سجل ٥٠٠ بنزين", 14), { length: "tiny", tone: "plain" });
  assertEquals(replyStyle("500 بنزين", 14).length, "tiny");
  assertEquals(replyStyle("أنا تعبان أوي ومخنوق من المصاريف", 14), { length: "normal", tone: "calm" });
  assertEquals(replyStyle("هو الكهربا هتغلى؟", 2).length, "short");
  assertStringIncludes(replyStyleLine(replyStyle("سجل ٥٠٠ بنزين", 9)), "٣ كلمات");
});

Deno.test("soul: cliche opener stripped, body kept", () => {
  assertEquals(stripClicheOpener("بصفتي مساعدك، رصيدك ٣٠٠٠"), "رصيدك ٣٠٠٠");
  assertEquals(stripClicheOpener("As an AI, your balance is 3000"), "your balance is 3000");
  assertEquals(stripClicheOpener("رصيدك ٣٠٠٠"), "رصيدك ٣٠٠٠");
});

Deno.test("soul: story capped at 400 chars", () => {
  const story = buildHouseStory(Array.from({ length: 10 }, (_, i) => `ملاحظة رقم ${i} ` + "ا".repeat(80)));
  assert(story.length > 0 && story.length <= HOUSE_STORY_MAX);
  assertEquals(buildHouseStory([]), "");
});

Deno.test("soul: story injected only when ZAD_SOUL=1", () => {
  const snap = { customer: {}, soul_reply_line: "LINE_X", house_story: "بيت فيه تلات عيال" };
  Deno.env.delete("ZAD_SOUL");
  assertEquals(soulRules(snap), []);
  assert(!buildChatSystemPrompt(snap).includes("**قصة البيت**"));
  Deno.env.set("ZAD_SOUL", "1");
  try {
    assertStringIncludes(buildChatSystemPrompt(snap), "**قصة البيت** (فهم داخلي، ماتقولهاش كأنها ملف): بيت فيه تلات عيال");
    assertStringIncludes(buildChatSystemPrompt(snap), "LINE_X");
  } finally {
    Deno.env.delete("ZAD_SOUL");
  }
});
