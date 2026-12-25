// البوت في الشات الخاص بس: الداخل من جروب بيترمي قبل أي حاجة، والخارج مابيروحش لربط قديم على جروب.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { isAdminUpdate, isPrivateUpdate } from "./telegram.ts";
import { listBoundChats, resolveChatId } from "./boundChats.ts";
import { adminChatId, isCustomerChatId, isPrivateChatId } from "../_shared/telegramChat.ts";

const from = { is_bot: false };

Deno.test("private message and button pass", () => {
  assert(isPrivateUpdate({ message: { from, chat: { type: "private" } } }));
  assert(isPrivateUpdate({ callback_query: { from, message: { chat: { type: "private" } } } }));
});

Deno.test("group, supergroup, channel and chat-less updates are dropped: messages, /start, codes, buttons", () => {
  for (const type of ["group", "supergroup", "channel"]) {
    for (const text of ["/start ABC123", "ABC123", "صرفت ٥٠"]) {
      assertEquals(isPrivateUpdate({ message: { from, chat: { type }, ...{ text } } }), false, `${type} ${text}`);
    }
    assertEquals(isPrivateUpdate({ callback_query: { from, message: { chat: { type } } } }), false, type);
  }
  assertEquals(isPrivateUpdate({ message: { from } }), false);
  assertEquals(isPrivateUpdate({ callback_query: { from } }), false);
  assertEquals(isPrivateUpdate(null), false);
});

Deno.test("the admin chat id is the only exemption, and an unset or broken env exempts nothing", () => {
  const group = { message: { from, chat: { id: -100, type: "supergroup" } } };
  const button = { callback_query: { from, message: { chat: { id: -100, type: "group" } } } };
  assert(isAdminUpdate(group, adminChatId("-100")));
  assert(isAdminUpdate(button, adminChatId("-100")));
  assertEquals(isAdminUpdate(group, adminChatId("-101")), false);
  for (const raw of [undefined, "", "abc", "0"]) assertEquals(isAdminUpdate(group, adminChatId(raw)), false, String(raw));
});

Deno.test("the admin chat is never a customer chat, even when it is private", () => {
  assert(isCustomerChatId(555, "-100"));
  assertEquals(isCustomerChatId(555, "555"), false);
  assertEquals(isCustomerChatId(-100, "-100"), false);
  assertEquals(isCustomerChatId(-7, undefined), false);
});

function bindings(rows: Array<{ user_id: string; chat_id: number }>) {
  let found = rows;
  const q = {
    select: () => q,
    not: () => q,
    order: () => q,
    range: (a: number, z: number) => (found = rows.slice(a, z + 1), q),
    eq: (_c: string, v: string) => (found = rows.filter((r) => r.user_id === v), q),
    maybeSingle: () => Promise.resolve({ data: found[0] ?? null, error: null }),
    then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: found, error: null }).then(ok),
  };
  // deno-lint-ignore no-explicit-any
  return { from: () => q } as any;
}

Deno.test("an old group binding resolves to no chat, for one account and for the cron lists", async () => {
  const rows = [{ user_id: "p", chat_id: 555 }, { user_id: "g", chat_id: -100123 }];
  assertEquals(await resolveChatId(bindings(rows), "p"), 555);
  assertEquals(await resolveChatId(bindings(rows), "g"), null);
  assertEquals(await resolveChatId(bindings(rows), "none"), null);
  assertEquals(await listBoundChats(bindings(rows)), [rows[0]]);
  assertEquals([isPrivateChatId(1), isPrivateChatId(-1), isPrivateChatId(null), isPrivateChatId(undefined)], [true, false, false, false]);
});

Deno.test("wiring: the entry drops before any DB write, and no sender reads chat ids on its own", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const serve = src.slice(src.indexOf("Deno.serve("));
  const guard = serve.indexOf("!isPrivateUpdate(update)");
  // شات الأدمن بيتوجه قبل أي handler عميل.
  assert(src.indexOf("adminRoute(ctx.update") > 0 && src.indexOf("adminRoute(ctx.update") < src.indexOf('bot.command("start"'));
  assert(src.indexOf("adminRoute(ctx.update") < src.indexOf("liveCustomerMessage(sb"));
  assert(guard > 0 && guard < serve.indexOf("createClient(SUPABASE_URL, SERVICE_ROLE_KEY);\n  if (!(await claimUpdate"));
  assert(guard < serve.indexOf("handleUpdate("));
  assert(!src.includes('.select("user_id,chat_id")'), "use listBoundChats");
  assert(!/function resolveChatId/.test(src), "use boundChats.ts");
  assert(/redeemLinkCode[^]{0,300}isCustomerChatId\(chatId\)\) return;/.test(src.slice(src.indexOf("async function redeemLinkCode"))));
  assert(src.slice(src.indexOf("async function retryFailedTurns")).slice(0, 1200).includes("isCustomerChatId(msg.chat_id)"));
});
