// الدعم بين العميل وشات الأدمن: التوجيه، شكل الرسالة، الرد، المحادثة الحية، والإغلاق.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { aboutTicket, adminRoute, replyPrompt, ticketButtons, ticketCard, ticketIdFrom } from "./supportDesk.ts";
import {
  closeByAdmin, deliverSupportReply, endByCustomer, liveCustomerMessage, openFromTelegram, relaySupportMessage,
  sendTicketToAdmin, whoIsTicket,
} from "./supportReply.ts";

const ID = "11111111-2222-4333-8444-555555555555";
const BOT = 42;
const reply = (text: string, from = BOT) => ({ text, from: { id: from } });

Deno.test("admin chat: only desk commands, ticket replies and buttons, and flyers; customer actions are ignored", () => {
  for (const text of ["/support a@b.co", "/extend@zadbot x 3"]) assertEquals(adminRoute({ message: { text } }, BOT).kind, "desk");
  assertEquals(adminRoute({ callback_query: { data: "sx:cancel" } }, BOT).kind, "desk");
  assertEquals(adminRoute({ callback_query: { data: `st:${ID}` } }, BOT), { kind: "button", ticketId: ID });
  assertEquals(adminRoute({ callback_query: { data: `sc:${ID}` } }, BOT), { kind: "close", ticketId: ID });
  assertEquals(adminRoute({ message: { photo: [1] } }, BOT).kind, "flyer");
  for (const text of ["/start ABC123", "/human", "/end", "/menu", "/tahlil", "ABC123", "صرفت ٥٠", "مين ده؟"]) {
    assertEquals(adminRoute({ message: { text } }, BOT).kind, "help", text);
  }
  assertEquals(adminRoute({ message: { voice: 1 } as never }, BOT).kind, "ignore");
  assertEquals(adminRoute({ callback_query: { data: `si:${ID}` } }, BOT), { kind: "who", ticketId: ID });
  assertEquals(adminRoute({ message: { text: "/support", reply_to_message: reply(aboutTicket(ID, "العميل: ألو")) } }, BOT), { kind: "who", ticketId: ID });
  assertEquals(adminRoute({ message: { text: "/support a@b.co", reply_to_message: reply(aboutTicket(ID, "x")) } }, BOT).kind, "desk");
  for (const data of ["b", "se:start", "dz:x:t", "st:nope"]) assertEquals(adminRoute({ callback_query: { data } }, BOT).kind, "ignore", data);
  for (const to of [aboutTicket(ID, "العميل: ألو"), replyPrompt(ID)]) {
    assertEquals(adminRoute({ message: { text: " تمام ", reply_to_message: reply(to) } }, BOT), { kind: "reply", ticketId: ID, text: "تمام" });
  }
  // رد على رسالة مش من البوت، أو رقم تذكرة جوه كلام العميل = مش رد.
  assertEquals(adminRoute({ message: { text: "x", reply_to_message: reply(aboutTicket(ID, "y"), 7) } }, BOT).kind, "help");
  assertEquals(ticketIdFrom(`صحة البحث\nتذكرة دعم ${ID}`), null);
});

const card = { id: ID, subject: "البنك", message: "مش بيقرا", contact_email: "a@b.co", conversation: [{ text: "جرّب كذا", isUser: false }] };

Deno.test("ticket card: a form ticket carries what the email does, minus the crash log; agent tickets stay minimal", () => {
  const form = ticketCard({ ...card, app_version: "1.4.0", device: "android 15", crash_log: "STACKTRACE" });
  for (const s of [ID, "البنك", "مش بيقرا", "a@b.co", "1.4.0 · android 15", "جرّب كذا", "سجل أعطال مرفق"]) assertStringIncludes(form, s);
  assert(!form.includes("STACKTRACE"));
  assertEquals(ticketIdFrom(form), ID);
  const agent = ticketCard({ ...card, app_version: "agent", device: "telegram" });
  assertStringIncludes(agent, "بوت تليجرام");
  assert(!agent.includes("a@b.co") && !agent.includes("جرّب كذا"));
  const live = ticketCard({ ...card, app_version: "live", device: "app", live: true });
  assertStringIncludes(live, "محادثة مباشرة");
  assertStringIncludes(live, "جرّب كذا");
  assert(!live.includes("a@b.co"));
  assertEquals(ticketButtons(ID, true)[0].map((b) => b.callback_data), [`st:${ID}`, `si:${ID}`, `sc:${ID}`]);
});

Deno.test("ticket card stays under Telegram's limit and keeps the newest conversation", () => {
  const long = ticketCard({
    ...card,
    message: "م".repeat(8000),
    conversation: Array.from({ length: 40 }, (_, i) => ({ text: `${i}-${"ك".repeat(2000)}`, isUser: true })),
  });
  assert(long.length <= 3900, String(long.length));
  assertStringIncludes(long, "39-");
  assert(!long.includes("العميل: 0-"));
});

type Answer = { data?: unknown; error?: { message: string } | null };

function fake(opts: { rpc?: Record<string, Answer>; rows?: Record<string, unknown[]>; chat?: number | null }) {
  const calls: Array<[string, unknown]> = [];
  const sb = {
    rpc: (name: string, args: unknown) => {
      calls.push([name, args]);
      return Promise.resolve({ data: null, error: null, ...opts.rpc?.[name] });
    },
    from: (table: string) => {
      let patch: unknown;
      const data = () => table === "telegram_bindings" ? null : (opts.rows?.[table] ?? []);
      const q: Record<string, unknown> = {
        maybeSingle: () =>
          Promise.resolve({
            data: table === "telegram_bindings" ? (opts.chat ? { chat_id: opts.chat } : null) : (data() as unknown[])[0] ?? null,
            error: null,
          }),
        update: (p: unknown) => (patch = p, calls.push([`update ${table}`, patch]), q),
        then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: data(), error: null }).then(ok),
      };
      for (const m of ["select", "eq", "is", "not"]) q[m] = () => q;
      return q;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
  return { sb, calls };
}

function wire(fail: number[] = []) {
  const sent: Array<[number, string]> = [];
  const pushed: string[] = [];
  return {
    sent,
    pushed,
    send: (chatId: number, text: string) => fail.includes(chatId) ? Promise.reject(new Error("blocked")) : (sent.push([chatId, text]), Promise.resolve()),
    push: (userId: string) => void pushed.push(userId),
  };
}

const answer = { adminChat: -100, messageId: 7, ticketId: ID, text: "اتصلحت" };
const ok = (live: boolean, channel = "telegram") => ({
  zad_support_reply: { data: { ok: true, user_id: "u", subject: "البنك", live, channel } },
});

Deno.test("admin reply: reaches that customer once; a redelivery sends nothing; a failed send tells the admin", async () => {
  const w = wire();
  const agentRows = { zad_support_tickets: [{ app_version: "agent" }] }; // تذكرة فتحها المساعد على تليجرام
  const said = await deliverSupportReply(fake({ rpc: ok(false), rows: agentRows, chat: 555 }).sb, answer, w.send, w.push);
  assertStringIncludes(said!, "على تليجرام");
  assertStringIncludes(said!, ID);
  assertEquals(w.sent.map((s) => s[0]), [555]);
  assertEquals(w.pushed, []); // تذكرة تليجرام: رسالة واحدة، من غير إشعار جهاز

  const dup = wire();
  assertEquals(await deliverSupportReply(fake({ rpc: { zad_support_reply: { data: { ok: false, reason: "duplicate" } } }, chat: 555 }).sb, answer, dup.send, dup.push), null);
  assertEquals([dup.sent.length, dup.pushed.length], [0, 0]);

  const failedSend = wire([555]);
  assertStringIncludes((await deliverSupportReply(fake({ rpc: ok(true), chat: 555 }).sb, answer, failedSend.send, failedSend.push))!, "ماوصلش على تليجرام");
  assertEquals(failedSend.pushed, ["u"]); // التليجرام وقع: الرد ماينضعش، بيروح إشعار
  assertStringIncludes((await deliverSupportReply(fake({ rpc: { zad_support_reply: { error: { message: "x" } } } }).sb, answer, w.send, w.push))!, "ماوصلش للعميل");
  // محادثة حية: وصلت = من غير تأكيد يزحم الشات.
  assertEquals(await deliverSupportReply(fake({ rpc: ok(true), chat: 555 }).sb, answer, wire().send, () => {}), null);
  // تذكرة من التطبيق (حية أو لأ): إشعار واحد وصفر تليجرام.
  for (const live of [true, false]) {
    const app = wire();
    await deliverSupportReply(fake({ rpc: ok(live, "app"), chat: 555 }).sb, answer, app.send, app.push);
    assertEquals([app.sent.length, app.pushed], [0, ["u"]]);
  }
  // ربط قديم على جروب مابيتبعتلوش: الرد بيروح إشعار بدل ما يضيع.
  const group = wire();
  await deliverSupportReply(fake({ rpc: ok(false), rows: agentRows, chat: -200 }).sb, answer, group.send, group.push);
  assertEquals([group.sent.length, group.pushed.length], [0, 1]);
});

Deno.test("a new ticket is one admin message; no admin chat closes a live one instead of swallowing messages", async () => {
  const w = wire();
  assertEquals(await sendTicketToAdmin(fake({ rows: { zad_support_tickets: [{ ...card, app_version: "agent" }] } }).sb, ID, -100, w.send), true);
  assertEquals(await sendTicketToAdmin(fake({}).sb, ID, -100, w.send), false); // محجوزة قبل كده
  assertEquals(w.sent.length, 1);
  const none = fake({});
  assertEquals(await sendTicketToAdmin(none.sb, ID, null, w.send), false);
  assertEquals(none.calls[0], ["zad_support_close", { p_ticket: ID, p_by: "unavailable" }]);
  // فشل الإرسال بيفك الحجز.
  const failed = fake({ rows: { zad_support_tickets: [{ ...card, app_version: "agent" }] } });
  await sendTicketToAdmin(failed.sb, ID, -100, () => Promise.reject(new Error("Telegram sendMessage failed (403)"))).catch(() => {});
  assertEquals(failed.calls.at(-1), ["update zad_support_tickets", { admin_notified_at: null }]);
});

Deno.test("a ticket is followed by who sent it; a card that fails does not lose the ticket", async () => {
  const rows = { zad_support_tickets: [{ ...card, user_id: "u", app_version: "agent" }] };
  const withAuth = (o: Parameters<typeof fake>[0]) =>
    Object.assign(fake(o).sb, { auth: { admin: { getUserById: () => Promise.resolve({ data: { user: { email: "a@b.test" } } }) } } }) as ReturnType<typeof fake>["sb"];
  const w = wire();
  assertEquals(await sendTicketToAdmin(withAuth({ rows, rpc: { zad_support_lookup: { data: { found: true, user_id: "u", name: "سارة", country: "EG" } } } }), ID, -100, w.send), true);
  assertEquals(w.sent.length, 2);
  for (const part of ["a@b.test", "سارة", "EG"]) assertStringIncludes(String(w.sent[1][1]), part);
  assertEquals(ticketIdFrom(String(w.sent[1][1])), ID); // Reply على البطاقة بيرد على التذكرة
  const bad = wire();
  assertEquals(await sendTicketToAdmin(withAuth({ rows, rpc: { zad_support_lookup: { error: { message: "x" } } } }), ID, -100, bad.send), true);
  assertEquals(bad.sent.length, 1);
});

Deno.test("relay: customer lines go to the admin; a close tells both sides, not the customer who closed", async () => {
  const row = (sender: string, via: string, body: string) => ({ zad_support_messages: [{ ticket_id: ID, user_id: "u", sender, via, body }], zad_support_tickets: [{ live_channel: "telegram" }] });
  const c = wire();
  await relaySupportMessage(fake({ rows: row("customer", "app", "ألو"), chat: 555 }).sb, 1, -100, c.send, c.push);
  assertEquals(c.sent, [[-100, aboutTicket(ID, "العميل: ألو")]]);
  const idle = wire();
  await relaySupportMessage(fake({ rows: row("system", "idle", "اتقفلت"), chat: 555 }).sb, 2, -100, idle.send, idle.push);
  assertEquals(idle.sent.map((s) => s[0]), [-100, 555]);
  assertEquals(idle.pushed, []); // تذكرة تليجرام: الإغلاق رسالة واحدة
  const appClose = wire();
  await relaySupportMessage(fake({ rows: { ...row("system", "idle", "اتقفلت"), zad_support_tickets: [{ live_channel: "app" }] }, chat: 555 }).sb, 4, -100, appClose.send, appClose.push);
  assertEquals([appClose.sent.map((s) => s[0]), appClose.pushed], [[-100], ["u"]]);
  const own = wire();
  await relaySupportMessage(fake({ rows: row("system", "customer", "اتقفلت"), chat: 555 }).sb, 3, -100, own.send, own.push);
  assertEquals([own.sent.map((s) => s[0]), own.pushed], [[-100], []]);
});

Deno.test("customer side: while live from Telegram the assistant is bypassed; otherwise it answers", async () => {
  const live = (channel: string) => ({ zad_support_live: { data: { ticket_id: ID, channel } }, zad_support_say: { data: { ok: true } } });
  const f = fake({ rpc: live("telegram") });
  assertEquals(await liveCustomerMessage(f.sb, "u", { text: "ألو", messageId: 9 }), "relayed");
  assertEquals(f.calls[1], ["zad_support_say", { p_user: "u", p_text: "ألو", p_via: "telegram", p_key: "tg:9" }]);
  assertEquals(await liveCustomerMessage(fake({ rpc: live("telegram") }).sb, "u", { messageId: 9 }), "textOnly");
  assertEquals(await liveCustomerMessage(fake({ rpc: live("app") }).sb, "u", { text: "صرفت ٥٠", messageId: 9 }), "pass");
  assertEquals(await liveCustomerMessage(fake({}).sb, "u", { text: "x", messageId: 9 }), "pass");

  assertEquals(await openFromTelegram(fake({ rpc: { zad_support_open_live: { data: { ok: true } } } }).sb, "u"), "opened");
  const end = fake({ rpc: live("telegram") });
  assertEquals(await endByCustomer(end.sb, "u"), "ended");
  assertEquals(end.calls[1], ["zad_support_close", { p_ticket: ID, p_by: "customer" }]);
  assertEquals(await endByCustomer(fake({}).sb, "u"), "notLive");
  assertEquals(await closeByAdmin(fake({ rpc: { zad_support_close: { data: { ok: true } } } }).sb, ID), null);
  assertStringIncludes((await closeByAdmin(fake({}).sb, ID))!, "مقفولة بالفعل");
});

Deno.test("a send that may have reached Telegram (timeout) keeps the claim; only a 4xx gives it back", async () => {
  const rows = { zad_support_tickets: [{ ...card, app_version: "agent" }] };
  const timeout = fake({ rows });
  await sendTicketToAdmin(timeout.sb, ID, -100, () => Promise.reject(new Error("request timed out"))).catch(() => {});
  assertEquals(timeout.calls.some((c) => c[0] === "update zad_support_tickets" && (c[1] as { admin_notified_at: unknown }).admin_notified_at === null), false);
  const rejected = fake({ rows });
  await sendTicketToAdmin(rejected.sb, ID, -100, () => Promise.reject(new Error("Telegram sendMessage failed (400)"))).catch(() => {});
  assertEquals(rejected.calls.at(-1), ["update zad_support_tickets", { admin_notified_at: null }]);
});

Deno.test("«مين العميل»: the ticket's owner card, still a ticket message; a ticket with no account says so", async () => {
  const withAuth = (o: Parameters<typeof fake>[0]) =>
    Object.assign(fake(o).sb, { auth: { admin: { getUserById: () => Promise.resolve({ data: { user: { email: "a@b.test" } } }) } } });
  const text = await whoIsTicket(withAuth({ rows: { zad_support_tickets: [{ user_id: "u1" }] }, rpc: { zad_support_lookup: { data: { found: true, user_id: "u1", name: "سامي" } } } }), ID, -100);
  for (const s of ["a@b.test", "سامي", "u1"]) assertStringIncludes(text, s);
  assertEquals(ticketIdFrom(text), ID); // a Reply to it still answers the customer
  assertStringIncludes(await whoIsTicket(withAuth({ rows: { zad_support_tickets: [{ user_id: null }] } }), ID, -100), "مش مربوطة بحساب");
});
