// Inline buttons that had no test: se:end, nrev, ckoff, mx:/mc:.
// index.ts starts a server on import, so its routes are checked from the source text (as parity_test does).
import { assert, assertEquals } from "jsr:@std/assert@1";
import { END_KEYBOARD } from "./supportReply.ts";
import {
  CHECKIN_OFF_CALLBACK,
  checkInBundleKeyboard,
  confirmMedicationKeyboard,
  notificationReviewKeyboard,
  parseCheckInCallback,
  parseMedicationCallback,
  parseMemoryCheckCallback,
  parseNotificationReviewCallback,
  parseTransactionProposalCallback,
} from "./telegram.ts";

const ID = "3f1a2b4c-5d6e-4f70-8a91-b2c3d4e5f607";
const indexSrc = () => Deno.readTextFileSync(new URL("./index.ts", import.meta.url));

Deno.test("se:end: the button, and the route that takes it", () => {
  assertEquals(END_KEYBOARD, [[{ text: "إنهاء المحادثة مع الدعم", callback_data: "se:end" }]]);
  const src = indexSrc();
  const route = src.match(/bot\.callbackQuery\(\/(\^se:[^/]+)\/,/);
  assert(route, "se: route not found in index.ts");
  const re = new RegExp(route[1]);
  assertEquals("se:end".match(re)?.[1], "end");
  for (const bad of ["se:", "se:stop", "se:end:x", "xse:end", "sx:end"]) assert(!re.test(bad), bad);
  assert(src.includes('ctx.callbackQuery.data === "se:start" ? "start" : "end"'));
});

Deno.test("nrev: the three buttons round-trip to their direction", () => {
  const buttons = notificationReviewKeyboard(ID).flat();
  assertEquals(buttons, [
    { text: "مصروف/سحب", callback_data: `nrev:${ID}:expense` },
    { text: "إيداع", callback_data: `nrev:${ID}:income` },
    { text: "تجاهل", callback_data: `nrev:${ID}:skip` },
  ]);
  assertEquals(buttons.map((b) => parseNotificationReviewCallback(b.callback_data ?? "")), [
    { eventId: ID, direction: "expense" },
    { eventId: ID, direction: "income" },
    { eventId: ID, direction: "skip" },
  ]);
  for (const b of buttons) assert(new TextEncoder().encode(b.callback_data).length <= 64);
});

Deno.test("nrev: malformed or foreign data is rejected", () => {
  for (const bad of ["nrev", `nrev:${ID}`, `nrev:${ID}:transfer`, `nrev:${ID}:skip:x`, "nrev:nope:skip", `pe:${ID}`, `d:${ID}:skip`]) {
    assertEquals(parseNotificationReviewCallback(bad), null, bad);
  }
});

Deno.test("ckoff: the button, and only that exact data mutes the check-in", () => {
  assertEquals(CHECKIN_OFF_CALLBACK, "ckoff");
  assertEquals(checkInBundleKeyboard([{ id: ID, label: "رز" }], true).at(-1), [{ text: "بطّل تسألني", callback_data: "ckoff" }]);
  // Not a check-in answer or a money decision, so no earlier parser takes it.
  assertEquals(parseCheckInCallback("ckoff"), null);
  assertEquals(parseTransactionProposalCallback("ckoff"), null);
  // Strict equality in the router: "ckoff:x" or "ck:off" never reaches the mute.
  assert(/if \(data === CHECKIN_OFF_CALLBACK\) \{[^}]*?agentExecute\(userId, "mute_checkin", \{\}\)/.test(indexSrc()));
});

Deno.test("mx:/mc: medication buttons round-trip to confirm and cancel", () => {
  const buttons = confirmMedicationKeyboard(ID).flat();
  assertEquals(buttons, [
    { text: "أكد وفعّل التذكير", callback_data: `mx:${ID}` },
    { text: "إلغاء", callback_data: `mc:${ID}` },
  ]);
  assertEquals(buttons.map((b) => parseMedicationCallback(b.callback_data ?? "")), [
    { action: "confirm", pendingId: ID },
    { action: "cancel", pendingId: ID },
  ]);
});

Deno.test("mx:/mc: malformed or foreign data is rejected, including the memory-check mc: buttons", () => {
  for (const bad of ["mc", "mc:", "mc:nope", `mc:${ID}:p`, `mc:${ID}:t`, `mc:${ID}:y`, `tc:${ID}`, `c:${ID}`]) {
    assertEquals(parseMedicationCallback(bad), null, bad);
  }
  assertEquals(parseMemoryCheckCallback(`mc:${ID}`), null);
});
