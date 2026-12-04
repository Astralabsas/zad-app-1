import { assertEquals } from "jsr:@std/assert@1";
import { createHold, firstCallMode, trackSink } from "./streamGate.ts";

Deno.test("firstCallMode: tool hint holds, no hint streams, later loops stay plain", () => {
  assertEquals(firstCallMode(0, true, 0), "stream");
  assertEquals(firstCallMode(0, true, 2), "hold");
  assertEquals(firstCallMode(1, true, 0), "plain");
  assertEquals(firstCallMode(0, false, 0), "plain");
});

Deno.test("hold keeps the text away from the client until taken", () => {
  const h = createHold();
  h.onText("أهلاً ");
  h.onText("بيك");
  assertEquals(h.size, 9);
  assertEquals(h.take(), "أهلاً بيك");
  assertEquals(h.take(), "");
  h.onText("x");
  h.discard();
  assertEquals(h.take(), "");
});

Deno.test("stream_reset is sent only when text already reached the client", () => {
  const log: string[] = [];
  const s = trackSink({ text: (d) => log.push(`t:${d}`), reset: () => log.push("reset") });
  assertEquals(s.resetIfEmitted(), false);
  assertEquals(log, []);
  s.text("مرحبا");
  assertEquals(s.resetIfEmitted(), true);
  assertEquals(s.resetIfEmitted(), false);
  s.text("جديد");
  assertEquals(log, ["t:مرحبا", "reset", "t:جديد"]);
});

Deno.test("status passes through and a sink without reset does not throw", () => {
  const log: string[] = [];
  const s = trackSink({ text: () => {}, status: (x) => log.push(x) });
  s.status("checking");
  s.text("a");
  s.resetIfEmitted();
  assertEquals(log, ["checking"]);
});
