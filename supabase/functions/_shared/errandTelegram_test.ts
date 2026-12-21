import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { errandKeyboard, parseErrandCallback } from "./errandTelegram.ts";

Deno.test("errandKeyboard - الشكل العام والزرارين", () => {
  const kb = errandKeyboard("123");
  assertEquals(kb.inline_keyboard.length, 1);
  assertEquals(kb.inline_keyboard[0].length, 2);
  assertEquals(kb.inline_keyboard[0][0].text, "هعملها");
  assertEquals(kb.inline_keyboard[0][0].callback_data, "er:123:a");
  assertEquals(kb.inline_keyboard[0][1].text, "مش هقدر");
  assertEquals(kb.inline_keyboard[0][1].callback_data, "er:123:d");
});

Deno.test("parseErrandCallback - round-trip للقبول", () => {
  const result = parseErrandCallback("er:abc:a");
  assertEquals(result, { id: "abc", accept: true });
});

Deno.test("parseErrandCallback - round-trip للرفض", () => {
  const result = parseErrandCallback("er:abc:d");
  assertEquals(result, { id: "abc", accept: false });
});

Deno.test("parseErrandCallback - يرجع null لو id فاضي", () => {
  assertEquals(parseErrandCallback("er::a"), null);
});

Deno.test("parseErrandCallback - يرجع null لو آخر حرف مش a أو d", () => {
  assertEquals(parseErrandCallback("er:x:z"), null);
});

Deno.test("parseErrandCallback - يرجع null لو مش بيبدأ بـ er:", () => {
  assertEquals(parseErrandCallback("xx:1:a"), null);
});

Deno.test("parseErrandCallback - يرجع null لو فيه استعملي زيادة", () => {
  assertEquals(parseErrandCallback("er:1:a:extra"), null);
});

Deno.test("parseErrandCallback - يرجع null لو string فاضي", () => {
  assertEquals(parseErrandCallback(""), null);
});

Deno.test("errandKeyboard - يرمي خطأ لو id فاضي", () => {
  assertThrows(() => errandKeyboard(""));
});

Deno.test("errandKeyboard - يرمي خطأ لو id كبير (70 حرف)", () => {
  const longId = "a".repeat(70);
  assertThrows(() => errandKeyboard(longId));
});

Deno.test("rejects a callback with no colon before the answer", () => {
  assertEquals(parseErrandCallback("er:abcxa"), null);
});
