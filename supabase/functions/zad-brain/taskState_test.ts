import { assertEquals } from "jsr:@std/assert@1";
import { type Answer, taskState } from "./taskState.ts";

Deno.test("taskState: every state from the row, the last answer and the clock", () => {
  const row = (status: string, done_at: string | null = null) => ({ status, done_at });
  const t = (r: ReturnType<typeof row>, a: Answer | null | undefined, end: number | null) => taskState(r, a, end, 1000);
  assertEquals(t(row("done"), null, 2000), "open"); // agreed, its time has not come
  assertEquals(t(row("accepted"), null, null), "open");
  assertEquals(t(row("done"), null, 500), "waiting"); // time passed, no word
  assertEquals(t(row("done", "x"), null, 500), "done");
  assertEquals(t(row("done"), "done", 500), "done");
  assertEquals(t(row("done"), "partial", 500), "partial");
  assertEquals(t(row("done"), "not_yet", 2000), "not_yet");
  assertEquals(t(row("done"), "cant", 500), "cant");
  assertEquals(t(row("declined"), null, 500), "cant");
});
