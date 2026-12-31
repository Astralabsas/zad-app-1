// News from home reaches somebody with no push permission and no Telegram: it is saved to the app's own page.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { supabaseDeliveryPort } from "./execMemberHandoff.ts";
import { supabaseAgentAskPort } from "./execAgentAsk.ts";

function fakeSb(insertError: string | null = null) {
  const saved: Array<Record<string, unknown>> = [];
  const from = (name: string) => {
    const q: Record<string, unknown> = {
      select: () => q, eq: () => q,
      maybeSingle: () => Promise.resolve({ data: name === "zad_users" ? { ui_language: "ar", country: "EG" } : null }),
      insert: (row: Record<string, unknown>) => {
        if (name === "app_notifications" && !insertError) saved.push(row);
        return Promise.resolve({ error: insertError ? { message: insertError } : null });
      },
      then: (done: (v: unknown) => unknown) => done({ data: [] }),
    };
    return q;
  };
  return { saved, sb: { from, rpc: () => Promise.resolve({ data: "Africa/Cairo" }) } as never };
}

Deno.test("somebody with no phone token and no Telegram still finds the answer in the app, once", async () => {
  const { sb, saved } = fakeSb();
  await supabaseAgentAskPort(sb).notify("u2", "كريم ردّ", "كريم: أيوه أقدر", ["أيوه أقدر", "كريم"]);
  assertEquals(saved.length, 1);
  assertEquals(saved[0].user_id, "u2");
  assert(String(saved[0].message).includes("أيوه أقدر"));
  assert(!saved[0].bot_push, "Telegram already gets its own copy");
});

Deno.test("a due hand-over saved in the app counts as delivered, and one saved nowhere does not", async () => {
  const send = (sb: never) => supabaseDeliveryPort(sb).send("u2", "تذكير من هالة", "هات العيش", undefined, ["هات العيش", "هالة"]);
  assertEquals(await send(fakeSb().sb), "sent");
  assertEquals(await send(fakeSb("down").sb), "none");
});
