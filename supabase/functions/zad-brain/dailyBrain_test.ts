import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  accountsOfPart,
  callPacer,
  CALLS_PER_WINDOW,
  DAILY_PARTS,
  RESEARCH_CALLS,
  researchTurns,
  RUN_CALLS,
  runDailyForUsers,
  trackedRun,
  WINDOW_MS,
} from "./dailyBrain.ts";
import { allPages } from "../_shared/allPages.ts";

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

Deno.test("sixty runs take 2,500 accounts exactly once, and a new account moves nobody", () => {
  const ids = Array.from({ length: 2500 }, () => crypto.randomUUID());
  const runs = (list: string[]) => Array.from({ length: 60 }, (_, part) => accountsOfPart(list, part, 60));
  const before = runs(ids);
  assertEquals(before.flat().sort(), [...ids].sort());
  const newcomer = "00000000-0000-4000-8000-000000000000";
  assertEquals(runs([...ids, newcomer]).map((r) => r.filter((u) => u !== newcomer)), before);
});

Deno.test("no more than the limit of calls in any window, on a fake clock", async () => {
  let clock = 0;
  const pace = callPacer(() => clock, (ms) => Promise.resolve(clock += ms));
  const calls: number[] = [];
  const costs = Array.from({ length: 60 }, (_, i) => i % 5 === 0 ? 1 + RESEARCH_CALLS : 1);
  await Promise.all(costs.map(async (cost) => {
    await pace(cost);
    for (let i = 0; i < cost; i++) calls.push(clock);
  }));
  assertEquals(calls.length, 96);
  for (const t of calls) {
    assert(calls.filter((u) => u >= t && u < t + WINDOW_MS).length <= CALLS_PER_WINDOW);
  }
  assert(clock < 4 * WINDOW_MS);
});

Deno.test("a morning run of 25 or 42 plans at most two windows, and everybody gets a research turn", () => {
  for (const n of [1, 13, 25, 42]) {
    const ids = Array.from({ length: n }, (_, i) => `u${i}`);
    const turned = new Set<string>();
    for (let day = 20_000; day < 20_030; day++) {
      const turns = researchTurns(ids, day);
      assert(n + turns.size * RESEARCH_CALLS <= RUN_CALLS);
      turns.forEach((u) => turned.add(u));
    }
    assertEquals(turned.size, n);
  }
  assertEquals(researchTurns([], 1).size, 0);
  assertEquals(researchTurns(Array.from({ length: 60 }, (_, i) => `u${i}`), 1).size, 0);
});

Deno.test("an old body keeps the ten runs", () => {
  const ids = Array.from({ length: 82 }, (_, i) => `u${i}`);
  assertEquals(accountsOfPart(ids, 3), [...ids].sort().filter((_, i) => i % DAILY_PARTS === 3));
});

Deno.test("a read past the cap is paged to the end, even when the server caps lower than asked", async () => {
  const rows = Array.from({ length: 2500 }, (_, i) => i);
  const read = await allPages<number>((from, to) =>
    Promise.resolve({ data: rows.slice(from, Math.min(to + 1, from + 700)), error: null })
  );
  assertEquals(read.data, rows);
  const failed = await allPages(() => Promise.resolve({ data: null, error: { message: "down" } }));
  assertEquals(failed, { data: null, error: { message: "down" } });
});
