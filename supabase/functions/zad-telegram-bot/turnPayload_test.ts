import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { agentTurnPayload } from "./turnPayload.ts";

const base = { userId: "u", message: "m", history: [] };

Deno.test("a voice-note turn asks the brain for voice_mode", () => {
  assertEquals(agentTurnPayload({ ...base, voiceMode: true }).voice_mode, true);
});

Deno.test("a text turn does not send voice_mode and keeps the telegram source", () => {
  const p = agentTurnPayload(base);
  assertEquals("voice_mode" in p, false);
  assertEquals(p.source, "telegram");
  assertEquals(p.confirm_writes, false);
});
