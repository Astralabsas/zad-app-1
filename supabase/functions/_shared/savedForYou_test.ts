import { assertEquals } from "jsr:@std/assert@1";
import { savedForYou, type SavedEvent } from "./savedForYou.ts";

Deno.test("window boundaries: event exactly at fromIso counted, at toIso not", () => {
  const fromIso = "2024-01-01T00:00:00.000Z";
  const toIso = "2024-01-02T00:00:00.000Z";

  const events: SavedEvent[] = [
    { kind: "cheaper_price", amount: 10, at: fromIso, label: "at from" },
    { kind: "cheaper_price", amount: 20, at: toIso, label: "at to" },
    { kind: "cheaper_price", amount: 30, at: "2024-01-01T12:00:00.000Z", label: "inside" },
  ];

  const result = savedForYou(events, fromIso, toIso);
  assertEquals(result.total, 40);
  assertEquals(result.byKind.cheaper_price, 40);
  assertEquals(result.top.length, 2);
});

Deno.test("negative, NaN, and 0 amounts are skipped", () => {
  const fromIso = "2024-01-01T00:00:00.000Z";
  const toIso = "2024-01-02T00:00:00.000Z";

  const events: SavedEvent[] = [
    { kind: "cheaper_price", amount: -5, at: "2024-01-01T01:00:00.000Z", label: "negative" },
    { kind: "cheaper_price", amount: NaN, at: "2024-01-01T02:00:00.000Z", label: "nan" },
    { kind: "cheaper_price", amount: 0, at: "2024-01-01T03:00:00.000Z", label: "zero" },
    { kind: "cheaper_price", amount: 10, at: "2024-01-01T04:00:00.000Z", label: "valid" },
  ];

  const result = savedForYou(events, fromIso, toIso);
  assertEquals(result.total, 10);
  assertEquals(result.byKind.cheaper_price, 10);
  assertEquals(result.top.length, 1);
  assertEquals(result.top[0].label, "valid");
});

Deno.test("rounding 0.1 + 0.2 gives 0.3", () => {
  const fromIso = "2024-01-01T00:00:00.000Z";
  const toIso = "2024-01-02T00:00:00.000Z";

  const events: SavedEvent[] = [
    { kind: "cheaper_price", amount: 0.1, at: "2024-01-01T01:00:00.000Z", label: "a" },
    { kind: "cheaper_price", amount: 0.2, at: "2024-01-01T02:00:00.000Z", label: "b" },
  ];

  const result = savedForYou(events, fromIso, toIso);
  assertEquals(result.total, 0.3);
  assertEquals(result.byKind.cheaper_price, 0.3);
});

Deno.test("top ordering and limit 3", () => {
  const fromIso = "2024-01-01T00:00:00.000Z";
  const toIso = "2024-01-02T00:00:00.000Z";

  const events: SavedEvent[] = [
    { kind: "cheaper_price", amount: 10, at: "2024-01-01T01:00:00.000Z", label: "small" },
    { kind: "cheaper_price", amount: 30, at: "2024-01-01T02:00:00.000Z", label: "large" },
    { kind: "cheaper_price", amount: 20, at: "2024-01-01T03:00:00.000Z", label: "medium" },
    { kind: "cheaper_price", amount: 40, at: "2024-01-01T04:00:00.000Z", label: "largest" },
  ];

  const result = savedForYou(events, fromIso, toIso);
  assertEquals(result.top.length, 3);
  assertEquals(result.top[0].label, "largest");
  assertEquals(result.top[1].label, "large");
  assertEquals(result.top[2].label, "medium");
});

Deno.test("empty input gives total 0 and all byKind 0", () => {
  const fromIso = "2024-01-01T00:00:00.000Z";
  const toIso = "2024-01-02T00:00:00.000Z";

  const result = savedForYou([], fromIso, toIso);
  assertEquals(result.total, 0);
  assertEquals(result.byKind, {
    cheaper_price: 0,
    avoided_waste: 0,
    cancelled_sub: 0,
    avoided_duplicate: 0,
  });
  assertEquals(result.top, []);
});
