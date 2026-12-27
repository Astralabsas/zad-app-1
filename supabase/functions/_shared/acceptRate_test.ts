import { assertEquals } from "jsr:@std/assert@1";
import { acceptRate, Event } from "./acceptRate.ts";

Deno.test("empty events array returns empty stats", () => {
  const result = acceptRate([], "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result, []);
});

Deno.test("events outside window are excluded", () => {
  const events: Event[] = [
    { kind: "reminder", reaction: "accepted", at: "2024-12-31T23:59:59Z" },
    { kind: "reminder", reaction: "accepted", at: "2025-01-02T00:00:00Z" },
  ];
  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result, []);
});

Deno.test("window edges: from is included, to is excluded", () => {
  const events: Event[] = [
    { kind: "reminder", reaction: "accepted", at: "2025-01-01T00:00:00Z" }, // inside (exact start)
    { kind: "reminder", reaction: "accepted", at: "2025-01-01T12:00:00Z" }, // inside
    { kind: "reminder", reaction: "accepted", at: "2025-01-02T00:00:00Z" }, // excluded (exact end)
  ];
  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result.length, 1);
  assertEquals(result[0].shown, 2);
});

Deno.test("rounding rate calculations", () => {
  // 1 accepted, 2 corrected out of 3 shown -> acceptRate = 1/3 = 0.33, correctRate = 2/3 = 0.67
  const events: Event[] = [
    { kind: "task", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "task", reaction: "corrected", at: "2025-01-01T02:00:00Z" },
    { kind: "task", reaction: "corrected", at: "2025-01-01T03:00:00Z" },
  ];
  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result[0].acceptRate, 0.33);
  assertEquals(result[0].correctRate, 0.67);
});

Deno.test("flag 'few' wins when shown < 5 even if wrong or noisy criteria met", () => {
  const events: Event[] = [
    { kind: "alert", reaction: "corrected", at: "2025-01-01T01:00:00Z" },
    { kind: "alert", reaction: "corrected", at: "2025-01-01T02:00:00Z" },
    { kind: "alert", reaction: "dismissed", at: "2025-01-01T03:00:00Z" },
    { kind: "alert", reaction: "ignored", at: "2025-01-01T04:00:00Z" },
  ];
  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result[0].shown, 4);
  assertEquals(result[0].flag, "few");
});

Deno.test("flags: wrong, noisy, ok when shown >= 5", () => {
  const events: Event[] = [
    // "wrong" kind: 1 corrected out of 5 -> correctRate = 0.2
    { kind: "wrongKind", reaction: "corrected", at: "2025-01-01T01:00:00Z" },
    { kind: "wrongKind", reaction: "accepted", at: "2025-01-01T02:00:00Z" },
    { kind: "wrongKind", reaction: "accepted", at: "2025-01-01T03:00:00Z" },
    { kind: "wrongKind", reaction: "accepted", at: "2025-01-01T04:00:00Z" },
    { kind: "wrongKind", reaction: "accepted", at: "2025-01-01T05:00:00Z" },

    // "noisyKind": 0 corrected, 3 dismissed + 1 ignored out of 5 -> (3+1)/5 = 0.8 >= 0.6
    { kind: "noisyKind", reaction: "dismissed", at: "2025-01-01T01:00:00Z" },
    { kind: "noisyKind", reaction: "dismissed", at: "2025-01-01T02:00:00Z" },
    { kind: "noisyKind", reaction: "dismissed", at: "2025-01-01T03:00:00Z" },
    { kind: "noisyKind", reaction: "ignored", at: "2025-01-01T04:00:00Z" },
    { kind: "noisyKind", reaction: "accepted", at: "2025-01-01T05:00:00Z" },

    // "okKind": 0 corrected, 1 dismissed, 4 accepted out of 5
    { kind: "okKind", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "okKind", reaction: "accepted", at: "2025-01-01T02:00:00Z" },
    { kind: "okKind", reaction: "accepted", at: "2025-01-01T03:00:00Z" },
    { kind: "okKind", reaction: "accepted", at: "2025-01-01T04:00:00Z" },
    { kind: "okKind", reaction: "dismissed", at: "2025-01-01T05:00:00Z" },
  ];

  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  const wrongStats = result.find((r) => r.kind === "wrongKind");
  const noisyStats = result.find((r) => r.kind === "noisyKind");
  const okStats = result.find((r) => r.kind === "okKind");

  assertEquals(wrongStats?.flag, "wrong");
  assertEquals(noisyStats?.flag, "noisy");
  assertEquals(okStats?.flag, "ok");
});

Deno.test("sorting by shown desc, then kind asc", () => {
  const events: Event[] = [
    { kind: "zebra", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "zebra", reaction: "accepted", at: "2025-01-01T02:00:00Z" },
    { kind: "apple", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "apple", reaction: "accepted", at: "2025-01-01T02:00:00Z" },
    { kind: "banana", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "banana", reaction: "accepted", at: "2025-01-01T02:00:00Z" },
    { kind: "banana", reaction: "accepted", at: "2025-01-01T03:00:00Z" },
  ];

  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result.map((r) => r.kind), ["banana", "apple", "zebra"]);
});

Deno.test("unknown kinds grouped separately", () => {
  const events: Event[] = [
    { kind: "custom_A", reaction: "accepted", at: "2025-01-01T01:00:00Z" },
    { kind: "custom_B", reaction: "snoozed", at: "2025-01-01T02:00:00Z" },
  ];
  const result = acceptRate(events, "2025-01-01T00:00:00Z", "2025-01-02T00:00:00Z");
  assertEquals(result.length, 2);
  assertEquals(result[0].kind, "custom_A");
  assertEquals(result[1].kind, "custom_B");
});
