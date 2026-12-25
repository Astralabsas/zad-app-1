// The wake and awareness tick runs in parts: every account exactly once over the parts, a family never split.
import { assertEquals } from "jsr:@std/assert";
import { runAware } from "./awareWiring.ts";
import { runFamilyAware } from "./familyAwareWiring.ts";
import { runRoutineDelegations } from "./routineDelegationTool.ts";
import { runWakeSuggestions } from "./wakeAlarm.ts";
import { runWeeklyPredictor } from "./weeklyPredictor.ts";
import type { RunPart } from "./dailyBrain.ts";

const ACCOUNTS = Array.from({ length: 1000 }, (_, i) => `u${String(i).padStart(4, "0")}`);
// Three members to a family.
const MEMBERS = ACCOUNTS.map((u, i) => ({ id: `m${u}`, family_id: `f${Math.floor(i / 3)}`, user_id: u, role: "admin", alias: u, member_kind: "adult", birth_year: 1985, balance: null, daily_limit: null }));
const TABLES: Record<string, unknown[]> = {
  family_members: MEMBERS,
  zad_users: ACCOUNTS.map((id) => ({ id, country: id, timezone: null, sleep_bed: "23:00", sleep_wake: "07:00" })),
  zad_routine_delegations: ACCOUNTS.map((u) => ({ id: `r${u}`, user_id: u, config: { weekday: "daily", hour: 0, items: ["x"] } })),
};

type Call = [string, ...unknown[]];
/** A read that answers from TABLES, pages like the API (1,000 rows at most) and reports each call. */
function fake(seen: (table: string, call: Call) => void) {
  // deno-lint-ignore no-explicit-any
  const query = (table: string, rows: unknown[]): any => {
    let from = 0, to = 999, one = false;
    const q: unknown = new Proxy({}, {
      get: (_t, name: string) => {
        if (name === "then") {
          const page = rows.slice(from, Math.min(to + 1, from + 1000));
          return (ok: (v: unknown) => unknown) => ok({ data: one ? null : page, error: null });
        }
        return (...args: unknown[]) => {
          seen(table, [name, ...args]);
          if (name === "range") [from, to] = args as number[];
          if (name === "maybeSingle") one = true;
          return q;
        };
      },
    });
    return q;
  };
  return {
    from: (t: string) => query(t, TABLES[t] ?? []),
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      seen("rpc", [name, args]);
      return query("rpc", name === "zad_active_user_ids" ? ACCOUNTS : []);
    },
    // deno-lint-ignore no-explicit-any
  } as any;
}

const on = () => "1";
const push = () => Promise.resolve("sent" as const);
const NOW = new Date("2026-12-24T09:00:00Z");
const PARTS: RunPart[] = Array.from({ length: 30 }, (_, part) => ({ part, parts: 30 }));

/** The accounts a run read one by one from [table]. */
async function handled(run: (sb: unknown) => Promise<unknown>, table: string, column: string): Promise<string[]> {
  const ids = new Set<string>();
  await run(fake((t, [name, a, b]) => {
    if (t === table && name === "eq" && a === column) ids.add(String(b));
  }));
  return [...ids];
}

const JOBS: Array<[string, (sb: never, run?: RunPart) => Promise<unknown>, string, string]> = [
  ["aware", (sb, run) => runAware(sb, push, NOW, run), "zad_users", "id"],
  ["weekly predictor", (sb, run) => runWeeklyPredictor(sb, push, NOW, { ...run, get: on }), "zad_users", "id"],
  ["routine", (sb, run) => runRoutineDelegations(sb, push, NOW, on, run), "zad_users", "id"],
];

for (const [name, job, table, column] of JOBS) {
  Deno.test(`${name}: each account exactly once over the parts, everyone without a part`, async () => {
    // deno-lint-ignore no-explicit-any
    const over: string[] = [];
    for (const p of PARTS) over.push(...await handled((sb) => job(sb as never, p), table, column));
    assertEquals(over.sort(), ACCOUNTS);
    assertEquals((await handled((sb) => job(sb as never), table, column)).sort(), ACCOUNTS);
  });
}

Deno.test("wake suggestions: each account exactly once over the parts, past the first 1,000 rows too", async () => {
  const many = Array.from({ length: 2500 }, (_, i) => ({ id: `w${i}`, country: `w${i}`, sleep_bed: "23:00", sleep_wake: "07:00" }));
  const before = TABLES.zad_users;
  TABLES.zad_users = many;
  try {
    const run = async (p?: RunPart) => {
      const ids: string[] = [];
      await runWakeSuggestions(fake((_t, [name, args]) => {
        if (name === "zad_market_timezone") ids.push((args as { p_country: string }).p_country);
      }), NOW.getTime(), undefined, p);
      return ids;
    };
    const all = many.map((u) => u.id).sort();
    const over: string[] = [];
    for (const p of PARTS) over.push(...await run(p));
    assertEquals(over.sort(), all);
    assertEquals((await run()).sort(), all);
  } finally {
    TABLES.zad_users = before;
  }
});

Deno.test("family awareness: every family exactly once over the parts, never split", async () => {
  const run = async (p?: RunPart) => {
    const families: string[] = [];
    await runFamilyAware(fake((t, [name, a, b]) => {
      if (t === "zad_appointments" && name === "in" && a === "user_id") families.push((b as string[]).join());
    }), push, NOW, p);
    return families;
  };
  const whole = new Map<string, string[]>();
  for (const m of MEMBERS) whole.set(m.family_id, [...(whole.get(m.family_id) ?? []), m.user_id]);
  const all = [...whole.values()].filter((u) => u.length > 1).map((u) => u.join()).sort();
  const over: string[] = [];
  for (const p of PARTS) over.push(...await run(p));
  assertEquals(over.sort(), all);
  assertEquals((await run()).sort(), all);
});
