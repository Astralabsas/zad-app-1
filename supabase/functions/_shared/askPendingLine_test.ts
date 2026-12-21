import { assertEquals } from "jsr:@std/assert@1";
import { askPendingLines, type SentAsk } from "./askPendingLine.ts";

const NOW = Date.parse("2024-01-10T12:00:00Z");

function mk(
  toAlias: string,
  question: string,
  created_at: string,
  status: string = "pending",
): SentAsk {
  return { toAlias, question, created_at, status };
}

Deno.test("age bucket 0h -> من شوية", () => {
  const asks = [mk("bob", "hi", "2024-01-10T11:30:00Z")];
  const out = askPendingLines(asks, NOW);
  assertEquals(out, ["سألت عقل bob «hi» من شوية ولسه مردش"]);
});

Deno.test("age bucket 5h -> من 5 ساعة", () => {
  const asks = [mk("bob", "hi", "2024-01-10T07:00:00Z")];
  const out = askPendingLines(asks, NOW);
  assertEquals(out, ["سألت عقل bob «hi» من 5 ساعة ولسه مردش"]);
});

Deno.test("age bucket 49h -> من 2 يوم", () => {
  const asks = [mk("bob", "hi", "2024-01-08T11:00:00Z")];
  const out = askPendingLines(asks, NOW);
  assertEquals(out, ["سألت عقل bob «hi» من 2 يوم ولسه مردش"]);
});

Deno.test("truncation at exactly 40 chars (no ellipsis)", () => {
  const q = "a".repeat(40);
  const asks = [mk("bob", q, "2024-01-10T11:30:00Z")];
  const out = askPendingLines(asks, NOW);
  assertEquals(out, [`سألت عقل bob «${q}» من شوية ولسه مردش`]);
});

Deno.test("truncation at 41 chars (with ellipsis)", () => {
  const q = "a".repeat(41);
  const asks = [mk("bob", q, "2024-01-10T11:30:00Z")];
  const out = askPendingLines(asks, NOW);
  const expected = `سألت عقل bob «${"a".repeat(40)}…» من شوية ولسه مردش`;
  assertEquals(out, [expected]);
});

Deno.test("status filter: only pending and delivered", () => {
  const asks = [
    mk("a", "q1", "2024-01-10T11:30:00Z", "pending"),
    mk("b", "q2", "2024-01-10T11:30:00Z", "delivered"),
    mk("c", "q3", "2024-01-10T11:30:00Z", "read"),
    mk("d", "q4", "2024-01-10T11:30:00Z", "sent"),
  ];
  const out = askPendingLines(asks, NOW);
  assertEquals(out.length, 2);
  assertEquals(out[0], "سألت عقل a «q1» من شوية ولسه مردش");
  assertEquals(out[1], "سألت عقل b «q2» من شوية ولسه مردش");
});

Deno.test("order: oldest first", () => {
  const asks = [
    mk("new", "q", "2024-01-10T11:30:00Z"),
    mk("old", "q", "2024-01-09T11:00:00Z"),
    mk("mid", "q", "2024-01-10T07:00:00Z"),
  ];
  const out = askPendingLines(asks, NOW);
  assertEquals(out[0], "سألت عقل old «q» من 1 يوم ولسه مردش");
  assertEquals(out[1], "سألت عقل mid «q» من 5 ساعة ولسه مردش");
  assertEquals(out[2], "سألت عقل new «q» من شوية ولسه مردش");
});

Deno.test("max limits results", () => {
  const asks = [
    mk("a", "q", "2024-01-08T00:00:00Z"),
    mk("b", "q", "2024-01-09T00:00:00Z"),
    mk("c", "q", "2024-01-10T00:00:00Z"),
    mk("d", "q", "2024-01-10T11:30:00Z"),
  ];
  const out = askPendingLines(asks, NOW, 2);
  assertEquals(out.length, 2);
  assertEquals(out[0], "سألت عقل a «q» من 2 يوم ولسه مردش");
  assertEquals(out[1], "سألت عقل b «q» من 1 يوم ولسه مردش");
});

Deno.test("bad date dropped", () => {
  const asks = [
    mk("good", "q", "2024-01-10T11:30:00Z"),
    mk("bad", "q", "not-a-date"),
    mk("bad2", "q", ""),
  ];
  const out = askPendingLines(asks, NOW);
  assertEquals(out.length, 1);
  assertEquals(out[0], "سألت عقل good «q» من شوية ولسه مردش");
});
