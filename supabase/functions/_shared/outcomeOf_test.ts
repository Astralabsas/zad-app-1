import { assertEquals } from "jsr:@std/assert@1";
import { handoffOutcome } from "./outcomeOf.ts";

Deno.test("handoffOutcome - status mapping", () => {
  const base = { kind: "errand", created_at: "2023-01-01T00:00:00Z" };

  assertEquals(handoffOutcome({ ...base, status: "done" })?.outcome, "good");
  assertEquals(handoffOutcome({ ...base, status: "declined" })?.outcome, "bad");
  assertEquals(handoffOutcome({ ...base, status: "expired" })?.outcome, "bad");
  assertEquals(handoffOutcome({ ...base, status: "failed" })?.outcome, "bad");
  assertEquals(handoffOutcome({ ...base, status: "cancelled" })?.outcome, "bad");

  assertEquals(handoffOutcome({ ...base, status: "accepted" }), null);
  assertEquals(handoffOutcome({ ...base, status: "pending" }), null);
  assertEquals(handoffOutcome({ ...base, status: "sent" }), null);
});

Deno.test("handoffOutcome - unknown kind null", () => {
  assertEquals(
    handoffOutcome({
      kind: "unknown",
      status: "done",
      created_at: "2023-01-01T00:00:00Z",
    }),
    null,
  );
});

Deno.test("handoffOutcome - unknown status null", () => {
  assertEquals(
    handoffOutcome({
      kind: "errand",
      status: "unknown",
      created_at: "2023-01-01T00:00:00Z",
    }),
    null,
  );
});

Deno.test("handoffOutcome - at fallback", () => {
  const kind = "errand";
  const status = "done";

  // updated_at parsable
  assertEquals(
    handoffOutcome({
      kind,
      status,
      created_at: "2023-01-01T00:00:00Z",
      updated_at: "2023-01-02T00:00:00Z",
    })?.at,
    "2023-01-02T00:00:00Z",
  );

  // updated_at not parsable, created_at parsable
  assertEquals(
    handoffOutcome({
      kind,
      status,
      created_at: "2023-01-01T00:00:00Z",
      updated_at: "invalid",
    })?.at,
    "2023-01-01T00:00:00Z",
  );

  // updated_at null, created_at parsable
  assertEquals(
    handoffOutcome({
      kind,
      status,
      created_at: "2023-01-01T00:00:00Z",
      updated_at: null,
    })?.at,
    "2023-01-01T00:00:00Z",
  );
});

Deno.test("handoffOutcome - both dates bad -> null", () => {
  assertEquals(
    handoffOutcome({
      kind: "errand",
      status: "done",
      created_at: "invalid",
      updated_at: "also-invalid",
    }),
    null,
  );
});
