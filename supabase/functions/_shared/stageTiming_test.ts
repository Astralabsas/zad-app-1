import { assertEquals, assertStringIncludes, assertFalse } from "jsr:@std/assert@1";
import { stageTimer, timingLogLine } from "./stageTiming.ts";

Deno.test("stage timer: each stage is the gap since the previous mark, total is from the start", () => {
  let t = 100;
  const c = stageTimer(() => t);
  t = 140; c.stage("account");
  t = 1_140; c.stage("transcribe");
  t = 1_400; c.stage("reply");
  assertEquals(c.done(), { account_ms: 40, transcribe_ms: 1_000, reply_ms: 260, total_ms: 1_300 });
});

Deno.test("stage timer: no stages gives just the total", () => {
  let t = 0;
  const c = stageTimer(() => t);
  t = 7;
  assertEquals(c.done(), { total_ms: 7 });
});

Deno.test("log line: numbers and safe tags only, free text and ids are dropped", () => {
  const line = timingLogLine(
    "zad-core-intelligence",
    "voice_agent",
    { transcribe_ms: 812.6, total_ms: 900, "bad key": 5, nan_ms: NaN },
    {
      ok: true,
      audio_kb: 41.2,
      provider: "groq",
      transcript: "اشتريت دواء من الصيدلية الكبيرة",
      user: "3f2b9c1e-aaaa-bbbb-cccc-1234567890ab user@example.com",
      "free text": "x",
      uid: "3f2b9c1e-aaaa-bbbb-cccc-1234567890ab",
    },
  );
  assertStringIncludes(line, "[VoiceTiming] ");
  const json = JSON.parse(line.slice("[VoiceTiming] ".length));
  assertEquals(json, {
    fn: "zad-core-intelligence", action: "voice_agent", transcribe_ms: 813, total_ms: 900,
    ok: true, audio_kb: 41, provider: "groq",
  });
  assertFalse(line.includes("example.com"));
});

Deno.test("log line: a tag can not overwrite a measured stage", () => {
  const json = JSON.parse(timingLogLine("f", "a", { total_ms: 5 }, { total_ms: 99 }).replace("[VoiceTiming] ", ""));
  assertEquals(json.total_ms, 5);
});
