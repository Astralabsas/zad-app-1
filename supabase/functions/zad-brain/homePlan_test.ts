import { assert, assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { resolveAuthedUserId } from "./auth.ts";
import { homePlan } from "./homePlan.ts";

type Rows = Record<string, unknown>[];
/** Every filter is accepted and ignored: a table answers with its rows, or with an error. */
function db(tables: Record<string, Rows>, broken?: string): SupabaseClient {
  const query = (table: string) => {
    let one = false;
    const chain: unknown = new Proxy({}, {
      get: (_, key) => {
        if (key === "then") {
          const rows = tables[table] ?? [];
          const out = table === broken ? { data: null, error: { message: "down" } } : { data: one ? rows[0] ?? null : rows, error: null };
          return (ok: (v: unknown) => void) => ok(out);
        }
        return () => {
          if (key === "maybeSingle" || key === "single") one = true;
          return chain;
        };
      },
    });
    return chain;
  };
  return { from: query, rpc: (name: string) => query(name) } as unknown as SupabaseClient;
}
const items = (n: number) => Array.from({ length: n }, (_, i) => ({ title: `مهمة ${i}`, is_completed: false, response_status: null }));
const family = (role: string) => ({ family_members: [{ user_id: "u", role, alias: "مريم", family_id: "f", is_home: true }, { user_id: "v", role: "member", alias: "كريم", family_id: "f", is_home: true }] });

Deno.test("the shape, and a long list is cut with the rest counted", async () => {
  const { ok, plan } = await homePlan(db({ ...family("admin"), family_chores: items(8), zad_cash_balance: [] }), "u");
  assert(ok && plan);
  assertEquals([plan.attention, plan.set, plan.done, plan.done_count, plan.money], [[], [], [], 0, null]);
  assertEquals([plan.left.length, plan.left[0], plan.more], [6, "«مهمة 0»: عليك", 2]);
});

Deno.test("a child and a home with nothing open get no plan", async () => {
  assertEquals(await homePlan(db({ ...family("child"), family_chores: items(2) }), "u"), { ok: true, plan: null });
  assertEquals(await homePlan(db(family("admin")), "u"), { ok: true, plan: null });
});

Deno.test("a failed read is said as a failure, not as nothing left", async () => {
  for (const table of ["zad_shopping_list", "zad_household_members"]) {
    assertEquals(await homePlan(db(family("admin"), table), "u"), { ok: false }, table);
  }
});

Deno.test("a user id in the body does not choose whose plan is read", async () => {
  const req = new Request("http://x", { headers: { Authorization: "Bearer mine" } });
  assertEquals(await resolveAuthedUserId(req, { user_id: "other" }, "service", () => Promise.resolve("me")), "me");
});
