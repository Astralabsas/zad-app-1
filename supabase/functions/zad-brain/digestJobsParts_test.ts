// 20261234080000: the last five jobs in parts. Every home once, a part run twice sends once, no `part` = everyone.
import { assertEquals } from "jsr:@std/assert@1";
import { accountsOfPart } from "./dailyBrain.ts";
import { runFamilyMeeting } from "./familyMeetingWiring.ts";
import { claimSend } from "../_shared/jobSends.ts";

// A table is a list of rows; only what these two readers call. `zad_job_sends` keeps its unique key.
function fakeDb(tables: Record<string, Record<string, unknown>[]>) {
  const sends = new Set<string>();
  return {
    from(name: string) {
      if (name === "zad_job_sends") {
        return {
          upsert: (r: Record<string, unknown>) => ({
            select: () => {
              const key = `${r.job}|${r.user_id}|${r.ref}|${r.day}`;
              const fresh = !sends.has(key);
              sends.add(key);
              return Promise.resolve({ data: fresh ? [r] : [], error: null });
            },
          }),
        };
      }
      const q: Record<string, unknown> = {};
      for (const m of ["select", "not", "in", "or", "order", "eq"]) q[m] = () => q;
      q.range = (from: number, to: number) => Promise.resolve({ data: (tables[name] ?? []).slice(from, to + 1), error: null });
      return q;
    },
  // deno-lint-ignore no-explicit-any
  } as any;
}

const families = Array.from({ length: 1200 }, (_, i) => `family-${i}`);
const db = () =>
  fakeDb({
    family_members: families.flatMap((f) => [1, 2].map((n) => ({ id: `${f}-m${n}`, family_id: f, user_id: `${f}-u${n}`, role: "admin", alias: "x" }))),
    family_chores: families.map((f) => ({ family_id: f, assigned_to: `${f}-m1`, title: "t", due_date: "2026-12-24", is_completed: false, completed_at: null })),
  });
const now = new Date("2026-12-25T05:10:00Z");

async function meet(sb: ReturnType<typeof db>, run: { part?: number; parts?: number }): Promise<string[]> {
  const got: string[] = [];
  await runFamilyMeeting(sb, (u) => (got.push(u), Promise.resolve("sent")), now, run);
  return got;
}

Deno.test("20 parts: every member of every family once, both members in the same part", async () => {
  const sb = db();
  const all: string[] = [];
  for (let part = 0; part < 20; part++) {
    const got = await meet(sb, { part, parts: 20 });
    for (const u of got.filter((u) => u.endsWith("-u1"))) assertEquals(got.includes(u.replace(/-u1$/, "-u2")), true);
    all.push(...got);
  }
  assertEquals(all.length, 2400);
  assertEquals(new Set(all).size, 2400);
});

Deno.test("a part run twice sends once; no part is everyone", async () => {
  const sb = db();
  const first = await meet(sb, { part: 3, parts: 20 });
  assertEquals(first.length > 0, true);
  assertEquals(await meet(sb, { part: 3, parts: 20 }), []);
  assertEquals((await meet(sb, {})).length, 2400 - first.length);
});

Deno.test("every account is in exactly one part", () => {
  const ids = Array.from({ length: 1000 }, (_, i) => `user-${i}`);
  for (const parts of [20, 30]) {
    const all = Array.from({ length: parts }, (_, p) => accountsOfPart(ids, p, parts)).flat();
    assertEquals(all.sort(), [...ids].sort());
  }
});

Deno.test("a claim that fails still sends", async () => {
  // deno-lint-ignore no-explicit-any
  const broken = { from: () => ({ upsert: () => ({ select: () => Promise.resolve({ data: null, error: { message: "x" } }) }) }) } as any;
  assertEquals(await claimSend(broken, "j", "u", "", "2026-12-24"), true);
});
