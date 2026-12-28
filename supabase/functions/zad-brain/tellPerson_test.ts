import { assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type PushDelivery, type TelegramDelivery, tellPerson } from "./push.ts";

const fakeSb = {} as SupabaseClient;

function makeSend(phoneResult: PushDelivery, tgResult: TelegramDelivery) {
  const deviceCalls: unknown[][] = [];
  const tgCalls: unknown[][] = [];
  return {
    deviceCalls,
    tgCalls,
    send: {
      pushToDevice: (...args: unknown[]) => {
        deviceCalls.push(args);
        return Promise.resolve(phoneResult);
      },
      pushToTelegram: (...args: unknown[]) => {
        tgCalls.push(args);
        return Promise.resolve(tgResult);
      },
    } as Parameters<typeof tellPerson>[3],
  };
}

Deno.test("tellPerson: capped on phone returns capped and does not call Telegram", async () => {
  const { send, deviceCalls, tgCalls } = makeSend("capped", "delivered");
  const extra = { route: "family", moment: "family_meeting" };
  const push = tellPerson(fakeSb, extra, { critical: false }, send);

  const res = await push("u1", "العنوان", "النص");
  assertEquals(res, "capped");
  assertEquals(deviceCalls.length, 1);
  assertEquals(deviceCalls[0], [fakeSb, "u1", "العنوان", "النص", extra, false, { critical: false }]);
  assertEquals(tgCalls.length, 0);
});

Deno.test("tellPerson: phone sent calls Telegram once with attentionCounted true", async () => {
  const { send, tgCalls } = makeSend("sent", "delivered");
  const push = tellPerson(fakeSb, { route: "home" }, false, send);

  const res = await push("u2", "تغيير", "الميعاد اتغير");
  assertEquals(res, "sent");
  assertEquals(tgCalls.length, 1);
  assertEquals(tgCalls[0][0], "u2");
  assertEquals(tgCalls[0][1], "تغيير");
  assertEquals(tgCalls[0][2], "الميعاد اتغير");
  assertEquals(tgCalls[0][14], true);
  // Every other optional argument is undefined or false.
  for (let i = 3; i < 14; i++) {
    assertEquals(tgCalls[0][i] === undefined || tgCalls[0][i] === false, true, `arg[${i}] must be undefined/false`);
  }
});

Deno.test("tellPerson: phone no_tokens and Telegram delivered returns sent", async () => {
  const { send, tgCalls } = makeSend("no_tokens", "delivered");
  const push = tellPerson(fakeSb, undefined, undefined, send);

  const res = await push("u3", "ملخص", "كله تمام");
  assertEquals(res, "sent");
  assertEquals(tgCalls.length, 1);
  assertEquals(tgCalls[0][14], true);
});

Deno.test("tellPerson: phone no_tokens and Telegram not_linked returns no_tokens", async () => {
  const { send, tgCalls } = makeSend("no_tokens", "not_linked");
  const push = tellPerson(fakeSb, undefined, undefined, send);

  const res = await push("u4", "ملخص", "كله تمام");
  assertEquals(res, "no_tokens");
  assertEquals(tgCalls.length, 1);
});
