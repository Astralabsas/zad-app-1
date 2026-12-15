import { assertEquals } from "jsr:@std/assert@1";
import { acceptRate, Event } from "./acceptRate.ts";

Deno.test("empty events returns empty array", () => {
  const result = acceptRate([], "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result, []);
});

Deno.test("window edges: from included, to excluded", () => {
  const events: Event[] = [
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T00:00:00Z" }, // included (from)
    { kind: "reminder", reaction: "accepted", at: "2023-01-02T00:00:00Z" }, // excluded (to)
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T12:00:00Z" }, // included
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result.length, 1);
  assertEquals(result[0].kind, "reminder");
  assertEquals(result[0].shown, 2);
  assertEquals(result[0].accepted, 2);
});

Deno.test("rounding to 2 decimals", () => {
  // 1/3 = 0.3333... -> 0.33
  const events: Event[] = [
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:01Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:02Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:03Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:04Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:05Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result[0].acceptRate, 0.17); // 1/6 = 0.1666... -> 0.17
  assertEquals(result[0].correctRate, 0);
});

Deno.test("flag 'few' wins over others", () => {
  // 4 events, all corrected (correctRate = 1.0 >= 0.2), but shown < 5 so flag is "few"
  const events: Event[] = [
    { kind: "test", reaction: "corrected", at: "2023-01-01T00:00:00Z" },
    { kind: "test", reaction: "corrected", at: "2023-01-01T00:00:01Z" },
    { kind: "test", reaction: "corrected", at: "2023-01-01T00:00:02Z" },
    { kind: "test", reaction: "corrected", at: "2023-01-01T00:00:03Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result[0].flag, "few");
});

Deno.test("flag 'wrong' when correctRate >= 0.2 and shown >= 5", () => {
  // 5 events, 1 corrected (correctRate = 0.2)
  const events: Event[] = [
    { kind: "test", reaction: "corrected", at: "2023-01-01T00:00:00Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:01Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:02Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:03Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:04Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result[0].flag, "wrong");
});

Deno.test("flag 'noisy' when (dismissed+ignored)/shown >= 0.6", () => {
  // 5 events, 3 dismissed, 2 accepted. correctRate = 0. (dismissed+ignored)/shown = 3/5 = 0.6
  const events: Event[] = [
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:00Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:01Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:02Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:03Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:04Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result[0].flag, "noisy");
});

Deno.test("flag 'ok' for normal case", () => {
  // 5 events, 3 accepted, 1 dismissed, 1 snoozed. correctRate = 0. (dismissed+ignored)/shown = 1/5 = 0.2
  const events: Event[] = [
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:01Z" },
    { kind: "test", reaction: "accepted", at: "2023-01-01T00:00:02Z" },
    { kind: "test", reaction: "dismissed", at: "2023-01-01T00:00:03Z" },
    { kind: "test", reaction: "snoozed", at: "2023-01-01T00:00:04Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result[0].flag, "ok");
});

Deno.test("sort by shown desc, then kind asc", () => {
  const events: Event[] = [
    // kind "b" has 5 events
    { kind: "b", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "b", reaction: "accepted", at: "2023-01-01T00:00:01Z" },
    { kind: "b", reaction: "accepted", at: "2023-01-01T00:00:02Z" },
    { kind: "b", reaction: "accepted", at: "2023-01-01T00:00:03Z" },
    { kind: "b", reaction: "accepted", at: "2023-01-01T00:00:04Z" },
    // kind "a" has 5 events
    { kind: "a", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "a", reaction: "accepted", at: "2023-01-01T00:00:01Z" },
    { kind: "a", reaction: "accepted", at: "2023-01-01T00:00:02Z" },
    { kind: "a", reaction: "accepted", at: "2023-01-01T00:00:03Z" },
    { kind: "a", reaction: "accepted", at: "2023-01-01T00:00:04Z" },
    // kind "c" has 3 events
    { kind: "c", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "c", reaction: "accepted", at: "2023-01-01T00:00:01Z" },
    { kind: "c", reaction: "accepted", at: "2023-01-01T00:00:02Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result.length, 3);
  assertEquals(result[0].kind, "a"); // shown=5, kind="a"
  assertEquals(result[1].kind, "b"); // shown=5, kind="b"
  assertEquals(result[2].kind, "c"); // shown=3
});

Deno.test("unknown kinds grouped separately", () => {
  const events: Event[] = [
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T00:00:00Z" },
    { kind: "suggestion", reaction: "dismissed", at: "2023-01-01T00:00:01Z" },
    { kind: "reminder", reaction: "dismissed", at: "2023-01-01T00:00:02Z" },
    { kind: "suggestion", reaction: "accepted", at: "2023-01-01T00:00:03Z" },
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T00:00:04Z" },
    { kind: "suggestion", reaction: "accepted", at: "2023-01-01T00:00:05Z" },
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T00:00:06Z" },
    { kind: "suggestion", reaction: "accepted", at: "2023-01-01T00:00:07Z" },
    { kind: "reminder", reaction: "accepted", at: "2023-01-01T00:00:08Z" },
    { kind: "suggestion", reaction: "accepted", at: "2023-01-01T00:00:09Z" },
  ];
  const result = acceptRate(events, "2023-01-01T00:00:00Z", "2023-01-02T00:00:00Z");
  assertEquals(result.length, 2);
  // Both have shown=5, so sort by kind asc: "reminder" < "suggestion"
  assertEquals(result[0].kind, "reminder");
  assertEquals(result[0].shown, 5);
  assertEquals(result[0].accepted, 4);
  assertEquals(result[1].kind, "suggestion");
  assertEquals(result[1].shown, 5);
  assertEquals(result[1].accepted, 4);
});
