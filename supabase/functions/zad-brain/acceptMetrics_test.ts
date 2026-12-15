import { assertEquals } from "jsr:@std/assert@1";
import { toEvents } from "./acceptMetrics.ts";
import { acceptRate } from "../_shared/acceptRate.ts";

Deno.test("toEvents maps outcomes and corrections", () => {
  const at = "2026-12-15T10:00:00Z";
  const ev = toEvents(
    [
      { kind: "a", shown_at: at, settled_at: at, outcome: "reward" },
      { kind: "a", shown_at: at, settled_at: at, outcome: "failure" },
      { kind: null, shown_at: at, settled_at: null, outcome: null },
    ],
    [{ kind: "a", created_at: at }],
  );
  assertEquals(ev.map((e) => e.reaction), ["accepted", "dismissed", "ignored", "corrected"]);
  assertEquals(ev[2].kind, "unknown");
  assertEquals(acceptRate(ev, "2026-12-15T00:00:00Z", "2026-12-16T00:00:00Z").find((k) => k.kind === "a")?.accepted, 1);
});
