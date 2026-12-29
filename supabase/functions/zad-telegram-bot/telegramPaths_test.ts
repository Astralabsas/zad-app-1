import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  ackCallback,
  claimPendingRow,
  downloadTelegramFile,
  repliedTextOf,
} from "./incomingFile.ts";
import { isHumanUpdate, type UpdateEnvelope } from "./telegram.ts";

const indexSrc = () => Deno.readTextFileSync(new URL("./index.ts", import.meta.url));

Deno.test("location: single share and initial live location pass; live location edited_message updates are dropped", () => {
  const single = {
    update_id: 101,
    message: {
      from: { is_bot: false },
      chat: { id: 42, type: "private" },
      location: { latitude: 30.0444, longitude: 31.2357 },
    },
  } as unknown as UpdateEnvelope;
  const liveStart = {
    update_id: 102,
    message: {
      from: { is_bot: false },
      chat: { id: 42, type: "private" },
      location: { latitude: 30.0444, longitude: 31.2357, live_period: 900 },
    },
  } as unknown as UpdateEnvelope;
  const liveTick = {
    update_id: 103,
    edited_message: {
      from: { is_bot: false },
      chat: { id: 42, type: "private" },
      location: { latitude: 30.0451, longitude: 31.2362, live_period: 900 },
    },
  } as unknown as UpdateEnvelope;
  assertEquals(isHumanUpdate(single), true);
  assertEquals(isHumanUpdate(liveStart), true);
  assertEquals(isHumanUpdate(liveTick), false);
});

Deno.test("ackCallback: Telegram 'query is too old' error never stops the button action", async () => {
  let actionRan = 0;
  const ok = await ackCallback({
    answerCallbackQuery: () => Promise.reject(new Error("400: Bad Request: query is too old and response timeout expired")),
  });
  actionRan++;
  assertEquals(ok, false);
  assertEquals(actionRan, 1);

  assertEquals(await ackCallback({ answerCallbackQuery: () => Promise.resolve(true) }), true);
});

Deno.test("claimPendingRow: atomic conditional claim lets only the first concurrent tap run", async () => {
  let status = "pending";
  const sb = {
    from: (_table: string) => ({
      update: (patch: { status: string }) => ({
        eq: (_c1: string, _v1: string) => ({
          eq: (_c2: string, expected: string) => ({
            select: (_cols: string) => {
              if (status === expected) {
                status = patch.status;
                return Promise.resolve({ data: [{ id: "row-1" }], error: null });
              }
              return Promise.resolve({ data: [], error: null });
            },
          }),
        }),
      }),
    }),
  };

  assertEquals(await claimPendingRow(sb, "telegram_pending_writes", "row-1"), "claimed");
  assertEquals(await claimPendingRow(sb, "telegram_pending_writes", "row-1"), "already");

  const failingSb = {
    from: () => ({
      update: () => ({
        eq: () => ({
          eq: () => ({
            select: () => Promise.resolve({ data: null, error: { message: "db down" } }),
          }),
        }),
      }),
    }),
  };
  assertEquals(await claimPendingRow(failingSb, "telegram_pending_writes", "row-1"), "error");
});

Deno.test("downloadTelegramFile: returns null on getFile error, missing file_path, HTTP failure, 0 bytes, or network throw", async () => {
  const okBytes = new Uint8Array([1, 2, 3]).buffer;
  let calls = 0;
  const okFetch = ((url: string | URL | Request) => {
    calls++;
    const s = String(url);
    if (s.includes("/getFile")) {
      return Promise.resolve(new Response(JSON.stringify({ ok: true, result: { file_path: "photos/a.jpg" } })));
    }
    return Promise.resolve(new Response(okBytes, { status: 200 }));
  }) as typeof fetch;
  const got = await downloadTelegramFile("tok", "file-1", okFetch);
  assertEquals(got?.byteLength, 3);
  assertEquals(calls, 2);

  const noPathFetch = (() => Promise.resolve(new Response(JSON.stringify({ ok: false })))) as typeof fetch;
  assertEquals(await downloadTelegramFile("tok", "file-2", noPathFetch), null);

  const cdnFailFetch = ((url: string | URL | Request) => {
    if (String(url).includes("/getFile")) {
      return Promise.resolve(new Response(JSON.stringify({ ok: true, result: { file_path: "voice/v.oga" } })));
    }
    return Promise.resolve(new Response("gone", { status: 404 }));
  }) as typeof fetch;
  assertEquals(await downloadTelegramFile("tok", "file-3", cdnFailFetch), null);

  const emptyBodyFetch = ((url: string | URL | Request) => {
    if (String(url).includes("/getFile")) {
      return Promise.resolve(new Response(JSON.stringify({ ok: true, result: { file_path: "photos/empty.jpg" } })));
    }
    return Promise.resolve(new Response(new Uint8Array(0), { status: 200 }));
  }) as typeof fetch;
  assertEquals(await downloadTelegramFile("tok", "file-4", emptyBodyFetch), null);

  const throwFetch = (() => Promise.reject(new Error("network reset"))) as typeof fetch;
  assertEquals(await downloadTelegramFile("tok", "file-5", throwFetch), null);
});

Deno.test("repliedTextOf: reads text or photo caption from reply_to_message, null on plain message", () => {
  assertEquals(repliedTextOf({ reply_to_message: { text: "فاتورة سوبرماركت النور" } }), "فاتورة سوبرماركت النور");
  assertEquals(repliedTextOf({ reply_to_message: { caption: "دوا فيتامين د" } }), "دوا فيتامين د");
  assertEquals(repliedTextOf({ reply_to_message: null }), null);
  assertEquals(repliedTextOf({}), null);
});

Deno.test("old button tap: main callback_query:data handler never leaves answerCallbackQuery uncaught", () => {
  const src = indexSrc();
  const bare = src.match(/await\s+ctx\.answerCallbackQuery\(\)\s*;/g) ?? [];
  assertEquals(bare.length, 0, "uncaught ctx.answerCallbackQuery() aborts the action on 'query is too old'");
});

Deno.test("pending confirmation claims must check returned rows so concurrent taps cannot run twice", () => {
  const src = indexSrc();
  const unsafe = src.match(
    /\.update\(\{\s*status:\s*"confirmed"\s*\}\)\s*\.eq\("id",\s*row\.id\)\s*\.eq\("status",\s*"pending"\)\s*;/g,
  ) ?? [];
  assertEquals(unsafe.length, 0, "conditional claim without .select('id') allows double execution on race");
});

Deno.test("voice download or empty transcription refunds charged voice quota like photo does", () => {
  const src = indexSrc();
  const start = src.indexOf('bot.on("message:voice"');
  const end = src.indexOf('bot.on(["message:video"', start);
  const voiceBlock = src.slice(start, end);
  assert(
    voiceBlock.includes("zad_entitlement_refund") && voiceBlock.includes('"voice"'),
    "message:voice must refund charged voice quota when download or transcription fails",
  );
});

Deno.test("retry queue preserves reply_to_message.caption as well as reply_to_message.text", () => {
  const src = indexSrc();
  assert(
    !src.includes("replied_to: ctx.message.reply_to_message?.text }"),
    "queued retry drops caption when user replied to a photo message",
  );
});

Deno.test("typing indicator failure cannot abort voice/photo handlers into silence", () => {
  const src = indexSrc();
  const uncaughtTyping = src.match(/await\s+ctx\.replyWithChatAction\("typing"\)\s*;/g) ?? [];
  assertEquals(uncaughtTyping.length, 0, "uncaught replyWithChatAction can drop photo/voice replies silently");
});

Deno.test("medicine photo insert failure never leaves the customer in silence", () => {
  const src = indexSrc();
  const start = src.indexOf('if (route === "pharmacy" && result.items.length > 0)');
  const end = src.indexOf("const lines = purchaseLinesFromPhoto(route ===", start);
  const pharmBlock = src.slice(start, end);
  assert(
    !pharmBlock.includes('if (fresh.length === 0) await ctx.reply("معلش، ملقتش أصناف واضحة في الصورة دي.");'),
    "when fresh.length > 0 and pending insert fails with no total/known lines, bot stays silent",
  );
});
