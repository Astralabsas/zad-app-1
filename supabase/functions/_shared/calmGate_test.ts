import { assertEquals } from "jsr:@std/assert";
import { calmGate, type CalmInput } from "./calmGate.ts";

Deno.test("calmGate rules", () => {
  // 1. critical -> now
  assertEquals(calmGate({ priority: "critical", quiet: true, sentToday: 10, dailyCap: 0, sameTopicLast6h: true }), "now");

  // 2. sameTopicLast6h -> drop
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: 0, dailyCap: 10, sameTopicLast6h: true }), "drop");

  // 3. quiet
  assertEquals(calmGate({ priority: "high", quiet: true, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "digest");
  assertEquals(calmGate({ priority: "normal", quiet: true, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "digest");
  assertEquals(calmGate({ priority: "low", quiet: true, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "drop");

  // 4. dailyCap
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: 5, dailyCap: 5, sameTopicLast6h: false }), "now"); // sent < cap + 1
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: 6, dailyCap: 5, sameTopicLast6h: false }), "digest"); // sent >= cap + 1
  assertEquals(calmGate({ priority: "normal", quiet: false, sentToday: 5, dailyCap: 5, sameTopicLast6h: false }), "digest");
  assertEquals(calmGate({ priority: "low", quiet: false, sentToday: 5, dailyCap: 5, sameTopicLast6h: false }), "drop");

  // 5. otherwise
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "now");
  assertEquals(calmGate({ priority: "normal", quiet: false, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "now");
  assertEquals(calmGate({ priority: "low", quiet: false, sentToday: 0, dailyCap: 10, sameTopicLast6h: false }), "digest");

  // Bad numbers
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: NaN, dailyCap: -1, sameTopicLast6h: false }), "digest"); // cap 0, sent treated as 1
  assertEquals(calmGate({ priority: "high", quiet: false, sentToday: Infinity, dailyCap: 10, sameTopicLast6h: false }), "digest"); // sent treated as 11
});
