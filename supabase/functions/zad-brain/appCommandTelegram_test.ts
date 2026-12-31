// Telegram can only turn some app screens into a button (APP_COMMAND_LINKS). On Telegram any other screen
// is refused, so Zad never says «I opened the screen» when nothing opens.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { APP_COMMAND_LINKS } from "../zad-telegram-bot/telegram.ts";
import { execCalendarGoals, TELEGRAM_OPENABLE_SCREENS } from "./execCalendarGoals.ts";
import type { AuditScope } from "./audit.ts";
import type { RunContext } from "./validators.ts";
import type { ToolDeps } from "./execDeps.ts";

const REFUSAL = "مرفوض: العميل بيكلمك على تليجرام ومفيش شاشة تتفتح من هنا. ماتقولش إنك فتحت شاشة: جاوبه هنا من البيانات، ولو الحاجة في التطبيق بس قوله يفتحها بنفسه.";

function fakeSb() {
  const inserts: Record<string, unknown>[] = [];
  const sb = {
    from: () => ({ insert: (v: Record<string, unknown>) => { inserts.push(v); return Promise.resolve({ error: null }); } }),
  };
  return { sb, inserts };
}

function run(screen: string, source: AuditScope["source"]) {
  const { sb, inserts } = fakeSb();
  const ctx = { observations: [] as unknown[] } as unknown as RunContext;
  const p = execCalendarGoals("app_command", sb as never, "u1", { screen, action: "open" }, {}, ctx, { source } as AuditScope, {} as ToolDeps);
  return p.then((text) => ({ text, inserts, observations: (ctx as unknown as { observations: unknown[] }).observations }));
}

Deno.test("the Telegram screen set is exactly the screens the bot can turn into a button", () => {
  assertEquals([...TELEGRAM_OPENABLE_SCREENS].sort(), Object.keys(APP_COMMAND_LINKS).sort());
});

Deno.test("on Telegram an app screen with no button is refused and nothing is written", async () => {
  const tg = await run("shopping", "telegram");
  assertEquals(tg.text, REFUSAL);
  assertEquals(tg.inserts.length, 0);
  assertEquals(tg.observations.length, 0);
  const app = await run("shopping", "app_chat");
  assertStringIncludes(app.text ?? "", "اتنفّذ أمر التطبيق");
  assertEquals(app.inserts.length, 1);
});

Deno.test("on Telegram a screen with a button still goes through", async () => {
  const tg = await run("pet", "telegram");
  assertStringIncludes(tg.text ?? "", "اتنفّذ أمر التطبيق");
});
