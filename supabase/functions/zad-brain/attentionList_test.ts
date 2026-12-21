import { assertEquals } from "jsr:@std/assert@1";
import { attentionTake } from "../_shared/attentionCap.ts";
import { pushToDevice } from "./push.ts";

// In-memory twin of zad_attention_take: cap 6 non-critical per user, critical always passes.
function gate() {
  const n = new Map<string, number>(); const seen: unknown[][] = [];
  const sb = {
    rpc: (_f: string, a: { p_user: string; p_channel: string; p_critical: boolean }) => {
      seen.push([a.p_channel, a.p_critical]);
      if (a.p_critical) return Promise.resolve({ data: true });
      const c = n.get(a.p_user) ?? 0;
      if (c >= 6) return Promise.resolve({ data: false });
      n.set(a.p_user, c + 1);
      return Promise.resolve({ data: true });
    },
    from: () => { throw new Error("stop before fcm"); },
  };
  return { sb: sb as never, seen };
}

Deno.test("cap holds across push + voice moment + telegram; urgent always passes", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  Deno.env.delete("FIREBASE_SERVICE_ACCOUNT");
  try {
    const { sb, seen } = gate();
    const out: unknown[] = [];
    for (const ch of ["push", "voice_moment", "telegram_push", "push", "voice_moment", "telegram_push"]) out.push(await attentionTake(sb, "u", ch));
    assertEquals(out, [true, true, true, true, true, true]);
    // the 7th item is refused on every path, including the default (bypass) pushToDevice
    assertEquals(await pushToDevice(sb, "u", "t", "b", { route: "x" }), "capped");
    assertEquals(await attentionTake(sb, "u", "telegram_push"), false);
    // urgent moment through the default gate still gets past the cap (no FCM creds in test)
    assertEquals(await pushToDevice(sb, "u", "t", "b", { moment: "dose_due" }), "no_credentials");
    // `false` = already counted: no gate call
    const before = seen.length;
    await pushToDevice(sb, "u", "t", "b", { route: "x" }, false, false);
    assertEquals(seen.length, before);
    assertEquals(seen[6], ["push", false]);
    assertEquals(seen[8], ["push", true]);
  } finally {
    Deno.env.delete("ZAD_ATTENTION_CAP");
  }
});

Deno.test("flag off: default pushToDevice makes no gate call", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "0");
  const { sb, seen } = gate();
  await pushToDevice(sb, "u", "t", "b");
  assertEquals(seen.length, 0);
});
