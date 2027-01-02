import { assertEquals } from "jsr:@std/assert@1";
import { CARD_ALREADY_HANDLED, CARD_EXPIRED, cardIdOf, confirmWithCard, parkAppCards } from "./pendingCard.ts";

type Row = Record<string, unknown>;

/** A tiny telegram_pending_tools: insert, filtered reads and conditional updates, like PostgREST. */
function fakeTable(rows: Row[] = []) {
  let n = 0;
  const calls: string[] = [];
  const sb = {
    from(table: string) {
      calls.push(table);
      const filters: Array<[string, unknown]> = [];
      let patch: Row | null = null;
      let inserted: Row | null = null;
      const match = () => rows.filter((r) => filters.every(([k, v]) => r[k] === v));
      const q = {
        insert(row: Row) {
          inserted = { id: `00000000-0000-0000-0000-${String(++n).padStart(12, "0")}`, status: "pending", ...row };
          rows.push(inserted);
          return q;
        },
        update(p: Row) {
          patch = p;
          return q;
        },
        select(_cols: string) {
          return q;
        },
        eq(k: string, v: unknown) {
          filters.push([k, v]);
          return q;
        },
        single: async () => ({ data: inserted, error: null }),
        maybeSingle: async () => ({ data: match()[0] ?? null, error: null }),
        then(resolve: (v: unknown) => void) {
          const hit = match();
          if (patch) for (const r of hit) Object.assign(r, patch);
          resolve({ data: hit.map((r) => ({ id: r.id })), error: null });
        },
      };
      return q;
    },
  };
  return { sb, rows, calls };
}

const U = "11111111-1111-1111-1111-111111111111";
const soon = () => new Date(Date.now() + 30 * 60_000).toISOString();

Deno.test("an app turn's cards are saved as app rows with no chat, and each card carries its id", async () => {
  const t = fakeTable();
  const out = await parkAppCards(t.sb, U, {
    ok: true,
    proposals: [{ tool: "set_monthly_limit", input: { amount: 5000 }, summary: "حد الشهر 5000" }],
  });
  assertEquals(t.rows.length, 1);
  assertEquals(t.rows[0].channel, "app");
  assertEquals(t.rows[0].chat_id, null);
  assertEquals(t.rows[0].user_id, U);
  assertEquals(t.rows[0].tool, "set_monthly_limit");
  assertEquals(t.rows[0].summary, "حد الشهر 5000");
  assertEquals((out.proposals as Row[])[0].pending_id, t.rows[0].id);
});

Deno.test("a turn with no cards saves nothing", async () => {
  const t = fakeTable();
  const payload = { ok: true, proposals: [] };
  assertEquals(await parkAppCards(t.sb, U, payload), payload);
  assertEquals(t.calls.length, 0);
});

Deno.test("the claim runs the tool once: the second confirm hears it was already done", async () => {
  const t = fakeTable();
  const out = await parkAppCards(t.sb, U, { proposals: [{ tool: "set_monthly_limit", input: { amount: 1 }, summary: "s" }] });
  const id = (out.proposals as Row[])[0].pending_id as string;
  let runs = 0;
  const run = async () => ({ ok: true, summary: "تمام", n: ++runs });
  const first = await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, run);
  assertEquals(first.ok, true);
  assertEquals(t.rows[0].status, "confirmed");
  const second = await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, run);
  assertEquals(second, { ok: false, error: "card_already_handled", summary: CARD_ALREADY_HANDLED });
  assertEquals(runs, 1);
});

Deno.test("a card confirmed elsewhere (Telegram's yes) runs nothing from the app", async () => {
  const id = "22222222-2222-2222-2222-222222222222";
  const t = fakeTable([{ id, user_id: U, tool: "set_monthly_limit", status: "confirmed", expires_at: soon(), channel: "app", chat_id: null }]);
  let runs = 0;
  const out = await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, async () => ({ ok: true, r: ++runs }));
  assertEquals(out, { ok: false, error: "card_already_handled", summary: CARD_ALREADY_HANDLED });
  assertEquals(runs, 0);
});

Deno.test("an expired card is cancelled and runs nothing", async () => {
  const id = "33333333-3333-3333-3333-333333333333";
  const t = fakeTable([{ id, user_id: U, tool: "set_monthly_limit", status: "pending", expires_at: new Date(Date.now() - 1000).toISOString() }]);
  let runs = 0;
  const out = await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, async () => ({ ok: true, r: ++runs }));
  assertEquals(out, { ok: false, error: "card_expired", summary: CARD_EXPIRED });
  assertEquals(t.rows[0].status, "cancelled");
  assertEquals(runs, 0);
});

Deno.test("a failed run puts the card back to pending so it can be confirmed again", async () => {
  const id = "44444444-4444-4444-4444-444444444444";
  const t = fakeTable([{ id, user_id: U, tool: "set_monthly_limit", status: "pending", expires_at: soon() }]);
  const out = await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, async () => ({ ok: false, summary: "مرفوض: x" }));
  assertEquals(out.ok, false);
  assertEquals(t.rows[0].status, "pending");
});

Deno.test("another person's card, or a different tool, is not claimed", async () => {
  const id = "55555555-5555-5555-5555-555555555555";
  const t = fakeTable([{ id, user_id: "99999999-9999-9999-9999-999999999999", tool: "set_monthly_limit", status: "pending", expires_at: soon() }]);
  let runs = 0;
  const run = async () => ({ ok: true, r: ++runs });
  assertEquals((await confirmWithCard(t.sb, U, { pending_id: id, tool: "set_monthly_limit" }, run)).ok, false);
  t.rows[0].user_id = U;
  assertEquals((await confirmWithCard(t.sb, U, { pending_id: id, tool: "delete_transaction" }, run)).ok, false);
  assertEquals(t.rows[0].status, "pending");
  assertEquals(runs, 0);
});

Deno.test("no id (the app in customers' hands today) runs exactly as before and touches no row", async () => {
  const t = fakeTable();
  let runs = 0;
  const out = await confirmWithCard(t.sb, U, { tool: "set_monthly_limit" }, async () => ({ ok: true, summary: "تمام", r: ++runs }));
  assertEquals(out, { ok: true, summary: "تمام", r: 1 });
  assertEquals(t.calls.length, 0);
  assertEquals(cardIdOf({ pending_id: "not-an-id" }), null);
  assertEquals(cardIdOf(null), null);
});
