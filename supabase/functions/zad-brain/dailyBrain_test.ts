import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { accountsOfPart, DAILY_PARTS, runDailyForUsers, trackedRun } from "./dailyBrain.ts";

Deno.test("each account once, in batches, and one failure does not stop the rest", async () => {
  const seen: string[] = [];
  let inFlight = 0;
  let peak = 0;
  const result = await runDailyForUsers(["a", "b", "b", "", "c", "d"], async (u) => {
    inFlight++;
    peak = Math.max(peak, inFlight);
    seen.push(u);
    await new Promise((r) => setTimeout(r, 1));
    inFlight--;
    if (u === "b") throw new Error("down");
    return u !== "c";
  }, 2);
  assertEquals(seen.sort(), ["a", "b", "c", "d"]);
  assertEquals(peak, 2);
  assertEquals(result, { started: 4, ok: 2, failed: 2 });
});

Deno.test("no accounts, nothing started", async () => {
  assertEquals(await runDailyForUsers([], () => Promise.resolve(true)), { started: 0, ok: 0, failed: 0 });
});

Deno.test("the ten runs together take every account exactly once, and no run is big", () => {
  const ids = Array.from({ length: 82 }, (_, i) => `u${i}`);
  const runs = Array.from({ length: DAILY_PARTS }, (_, part) => accountsOfPart(ids, part));
  assertEquals(runs.flat().sort(), [...ids].sort());
  assertEquals(Math.max(...runs.map((r) => r.length)), 9);
});

Deno.test("a call that names no part takes everybody", () => {
  for (const part of [undefined, null, "3"]) assertEquals(accountsOfPart(["a", "b"], part), ["a", "b"]);
});

Deno.test("a run leaves an alarm row only when it lost accounts or was stopped half way", async () => {
  const table = new Map<string, string>();
  const rows = () => ({
    upsert: (r: { kind: string; state: string }) => {
      table.set(r.kind, r.state);
      return Promise.resolve({ error: null });
    },
    delete: () => ({
      eq: (_: string, kind: string) => {
        table.delete(kind);
        return Promise.resolve({ error: null });
      },
    }),
  });
  await trackedRun(rows, "nightly:1", 2, () => Promise.resolve({ started: 2, ok: 2, failed: 0 }));
  assertEquals(table.size, 0);
  await trackedRun(rows, "nightly:2", 3, () => Promise.resolve({ started: 3, ok: 1, failed: 2 }));
  assertEquals(JSON.parse(table.get("job_lost:nightly:2")!), { started: 3, ok: 1, failed: 2 });
  trackedRun(rows, "daily:3", 4, () => new Promise(() => {})); // the platform stops the worker: work never returns
  await new Promise((r) => setTimeout(r, 1));
  assertEquals(JSON.parse(table.get("job_lost:daily:3")!), { started: 4 });
});
