import { assertEquals } from "jsr:@std/assert@1";
import { approvalNudge, type Waiting } from "./approvalNudge.ts";

Deno.test("none old enough -> null", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const items: Waiting[] = [
    { id: "1", what: "A", fromAlias: "Ali", created_at: "2024-01-01T11:00:00Z" },
  ];
  assertEquals(approvalNudge(items, now, 6), null);
});

Deno.test("boundary exactly minHours kept", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const items: Waiting[] = [
    { id: "1", what: "A", fromAlias: "Ali", created_at: "2024-01-01T06:00:00Z" },
  ];
  assertEquals(approvalNudge(items, now, 6), "Ali مستني موافقتك على «A»");
});

Deno.test("one item", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const items: Waiting[] = [
    { id: "1", what: "A", fromAlias: "Ali", created_at: "2024-01-01T00:00:00Z" },
  ];
  assertEquals(approvalNudge(items, now, 6), "Ali مستني موافقتك على «A»");
});

Deno.test("many items (oldest chosen)", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const items: Waiting[] = [
    { id: "1", what: "New", fromAlias: "Bob", created_at: "2024-01-01T05:00:00Z" },
    { id: "2", what: "Old", fromAlias: "Ali", created_at: "2024-01-01T00:00:00Z" },
  ];
  assertEquals(
    approvalNudge(items, now, 6),
    "عندك 2 حاجات مستنية موافقتك، أقدمهم «Old» من Ali",
  );
});

Deno.test("truncation 30 chars", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const what30 = "a".repeat(30);
  const items: Waiting[] = [
    { id: "1", what: what30, fromAlias: "Ali", created_at: "2024-01-01T00:00:00Z" },
  ];
  assertEquals(
    approvalNudge(items, now, 6),
    `Ali مستني موافقتك على «${what30}»`,
  );
});

Deno.test("truncation 31 chars", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const what31 = "a".repeat(31);
  const items: Waiting[] = [
    { id: "1", what: what31, fromAlias: "Ali", created_at: "2024-01-01T00:00:00Z" },
  ];
  assertEquals(
    approvalNudge(items, now, 6),
    `Ali مستني موافقتك على «${"a".repeat(30)}…»`,
  );
});

Deno.test("bad date ignored", () => {
  const now = Date.parse("2024-01-01T12:00:00Z");
  const items: Waiting[] = [
    { id: "1", what: "A", fromAlias: "Ali", created_at: "not-a-date" },
  ];
  assertEquals(approvalNudge(items, now, 6), null);
});
