import { assertEquals } from "jsr:@std/assert@1";
import { expiryStep } from "./errandExpiry.ts";

Deno.test("non-open statuses keep", () => {
  const now = "2024-01-01T00:00:00Z";
  const created = "2023-12-31T00:00:00Z";
  assertEquals(
    expiryStep({ status: "cancelled", createdIso: created, urgent: true, toAlias: "a" }, now),
    { kind: "keep" },
  );
  assertEquals(
    expiryStep({ status: "expired", createdIso: created, urgent: false, toAlias: "a" }, now),
    { kind: "keep" },
  );
});

Deno.test("invalid dates keep", () => {
  const now = "2024-01-01T00:00:00Z";
  assertEquals(
    expiryStep({ status: "pending", createdIso: "not-a-date", urgent: true, toAlias: "a" }, now),
    { kind: "keep" },
  );
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T00:00:00Z", urgent: true, toAlias: "a" }, "bad"),
    { kind: "keep" },
  );
});

Deno.test("urgent boundaries", () => {
  const now = "2024-01-01T00:00:00Z";
  // just below 1h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T23:59:59Z", urgent: true, toAlias: "a" }, now),
    { kind: "keep" },
  );
  // at 1h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T23:00:00Z", urgent: true, toAlias: "a" }, now),
    { kind: "nudge" },
  );
  // already nudged
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T23:00:00Z", urgent: true, toAlias: "a", nudgedIso: "2023-12-31T23:30:00Z" }, now),
    { kind: "keep" },
  );
  // just below 3h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T21:00:01Z", urgent: true, toAlias: "a" }, now),
    { kind: "nudge" },
  );
  // at 3h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T21:00:00Z", urgent: true, toAlias: "a" }, now),
    { kind: "expire", senderText: "a مارّدش على الطلب. تحب تبعته لحد تاني؟" },
  );
});

Deno.test("not urgent boundaries", () => {
  const now = "2024-01-01T00:00:00Z";
  // just below 12h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T12:00:01Z", urgent: false, toAlias: "a" }, now),
    { kind: "keep" },
  );
  // at 12h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T12:00:00Z", urgent: false, toAlias: "a" }, now),
    { kind: "nudge" },
  );
  // already nudged
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T12:00:00Z", urgent: false, toAlias: "a", nudgedIso: "2023-12-31T13:00:00Z" }, now),
    { kind: "keep" },
  );
  // just below 24h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T00:00:01Z", urgent: false, toAlias: "a" }, now),
    { kind: "nudge" },
  );
  // at 24h
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T00:00:00Z", urgent: false, toAlias: "a" }, now),
    { kind: "expire", senderText: "a مارّدش على الطلب. تحب تبعته لحد تاني؟" },
  );
});

Deno.test("null alias", () => {
  const now = "2024-01-01T00:00:00Z";
  assertEquals(
    expiryStep({ status: "pending", createdIso: "2023-12-31T21:00:00Z", urgent: true, toAlias: null }, now),
    { kind: "expire", senderText: "محدش مارّدش على الطلب. تحب تبعته لحد تاني؟" },
  );
});

Deno.test("a delivered errand nobody answered expires too", () => {
  assertEquals(
    expiryStep({ status: "delivered", createdIso: "2026-12-20T00:00:00Z", urgent: false, toAlias: "Son" }, "2026-12-21T00:00:00Z"),
    { kind: "expire", senderText: "Son مارّدش على الطلب. تحب تبعته لحد تاني؟" },
  );
});
