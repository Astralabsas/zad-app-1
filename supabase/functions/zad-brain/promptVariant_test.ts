import { assert, assertEquals } from "jsr:@std/assert@1";
import { CHAT_TOOLS, lazyToolsForCall, onDemandPrompt, toolsForCall } from "./index.ts";
import { inShortPrompt, shortNightDay } from "./promptVariant.ts";

const first = () => lazyToolsForCall(CHAT_TOOLS, [], [], [], false) ?? toolsForCall(CHAT_TOOLS, [], [], 0);

Deno.test("variant short: the first call offers the lean tool set, without it the full set, and it does not leak", async () => {
  const prev = Deno.env.get("ZAD_ONDEMAND_PROMPT");
  Deno.env.delete("ZAD_ONDEMAND_PROMPT");
  try {
    const full = first();
    const lean = await inShortPrompt(async () => {
      await Promise.resolve();
      return first();
    });
    assert(JSON.stringify(lean).length < JSON.stringify(full).length);
    assert(lean.some((t) => t.name === "load_tools"));
    assert(!full.some((t) => t.name === "load_tools"));

    // طلب عادي شغال في نفس الوقت مع لفة التقييم.
    let seen: boolean | undefined;
    await Promise.all([
      inShortPrompt(() => new Promise((r) => setTimeout(r, 5))),
      new Promise<void>((r) => setTimeout(() => { seen = onDemandPrompt(); r(); }, 1)),
    ]);
    assertEquals(seen, false);
    assertEquals(first(), full);
  } finally {
    if (prev !== undefined) Deno.env.set("ZAD_ONDEMAND_PROMPT", prev);
  }
});

// طلب شات شايل variant: الكود مابيقراهوش غير جوه eval_run وبعد سر الكرون.
Deno.test("variant is read only inside eval_run, after the cron secret check", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const reads = [...src.matchAll(/\bbody\??(\.variant\b|\[["']variant["']\])/g)];
  assertEquals(reads.length, 1);
  const start = src.indexOf('if (body.action === "eval_run")');
  const secret = src.indexOf('"ZAD_PROACTIVE_CRON_SECRET"', start);
  const end = src.indexOf('if (body.action === "', start + 10);
  assert(start < secret && secret < reads[0].index && reads[0].index < end);
  assertEquals(src.split("inShortPrompt(").length - 1, 1);
});

Deno.test("short night has its own row key, a century back", () => {
  assertEquals(shortNightDay("2026-12-26"), "1926-12-26");
});
