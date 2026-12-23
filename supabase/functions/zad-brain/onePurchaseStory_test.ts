// «اشتريت دوا الضغط لماما بـ 120»: the TypeScript half of supabase/sql/tests/one_purchase_story_test.sql, for the steps
// that never reach SQL. Red today on purpose, so it runs only when asked: ZAD_STORY=1 deno test -A <this file>.
// Drop the `ignore` when the five places pass.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { runTool } from "./index.ts";
import { freshContext } from "./validators.ts";

const SON = "11111111-1111-1111-1111-111111111111";
const MOM = "22222222-2222-2222-2222-222222222222";
const ignore = !Deno.env.get("ZAD_STORY");

type Row = Record<string, unknown>;

/** Records what the tool sends to the door; reads answer from `tables`, the money door answers like the real one. */
function fakeSb(tables: Record<string, Row[]>) {
  const intents: Row[] = [];
  const inserts: Array<{ table: string; row: Row }> = [];
  const builder = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let single = false;
    const b: Record<string, unknown> = {};
    for (const m of ["select", "order", "limit", "gte", "lte", "or", "is", "upsert", "update"]) b[m] = () => b;
    b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
    b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
    b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
    b.maybeSingle = b.single = () => (single = true, b);
    b.insert = (row: Row | Row[]) => {
      for (const r of Array.isArray(row) ? row : [row]) inserts.push({ table, row: r });
      return b;
    };
    b.then = (ok: (v: unknown) => unknown) => {
      const all = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
      return ok({ data: single ? all[0] ?? null : all, error: null });
    };
    return b;
  };
  const sb = {
    from: builder,
    rpc: (name: string, args: Record<string, unknown>) => {
      if (name === "zad_family_share_granted") return Promise.resolve({ data: true, error: null });
      if (name !== "zad_commit_intent") return Promise.resolve({ data: null, error: null });
      const it = args.p_intent as Row;
      intents.push(it);
      const after = it.kind === "money.purchase"
        ? { ok: true, status: "recorded", transaction_id: "t1", pharmacy: { restocked: 1 }, pantry: {}, skipped: [] }
        : { id: "row" };
      return Promise.resolve({ data: { ok: true, duplicate: false, row_id: "t1", after, payload: { after } }, error: null });
    },
  };
  return { sb, intents, inserts };
}

const home = () => ({
  family_members: [{ family_id: "f", user_id: SON, alias: "رب الأسرة" }, { family_id: "f", user_id: MOM, alias: "ماما" }],
  zad_family_shares: [{ viewer_id: SON, owner_id: MOM, scope: "medicines", status: "granted" }],
  zad_customer_profile: [{ user_id: SON, household_role: "son" }, { user_id: MOM, household_role: "mother" }],
  zad_pharmacy_items: [{ id: "m1", user_id: MOM, name: "دوا الضغط", remaining_quantity: 4, dose_times: "08:00,20:00", for_person: null }],
});

const run = (sb: unknown, tool: string, input: Row, source = "app") =>
  // deno-lint-ignore no-explicit-any
  runTool(sb as any, SON, tool, input, {}, freshContext(SON), { source, runId: null } as any);

const purchase = {
  amount: 120, txn_kind: "expense", title: "دوا الضغط لماما", category: "الرعاية الصحية", for_person: "ماما",
  lines: [{ name: "دوا الضغط", to: "pharmacy" }],
};

Deno.test({
  name: "story app chat: the purchase says whose medicine it is (pharmacy)",
  ignore,
  fn: async () => {
    const { sb, intents } = fakeSb(home());
    await run(sb, "log_transaction", purchase);
    const sent = intents.find((i) => i.kind === "money.purchase");
    assert(sent, "no money.purchase sent");
    const bought = (sent.payload as { purchase: Row }).purchase;
    const all = JSON.stringify(bought);
    assert(all.includes(MOM) || all.includes('"for_person"') || all.includes('"item_id"'), `the door is told nothing about mum: ${all}`);
  },
});

Deno.test({
  name: "story app chat: mum is told (family)",
  ignore,
  fn: async () => {
    const { sb, inserts } = fakeSb(home());
    await run(sb, "log_transaction", purchase);
    assert(inserts.some((i) => i.table === "app_notifications" && i.row.user_id === MOM), "no notice for mum");
  },
});

Deno.test({
  name: "story app chat: add_pharmacy_item with a bought quantity adds to the stock, it does not replace it",
  ignore,
  fn: async () => {
    const { sb, intents } = fakeSb(home());
    await run(sb, "add_pharmacy_item", { name: "دوا الضغط", for_person: "ماما", quantity: 30 });
    const patch = (intents.find((i) => i.kind === "pharmacy.updated")?.payload as { patch?: Row })?.patch;
    assertEquals(patch?.remaining_quantity, 34, "4 in stock + 30 bought");
  },
});

Deno.test({
  name: "story telegram: the confirmed expense keeps «لمين» like the app's confirm card",
  ignore,
  fn: async () => {
    // The bot holds the proposal in telegram_pending_writes and rebuilds the tool input from that row on confirm.
    const bot = await Deno.readTextFile(new URL("../zad-telegram-bot/index.ts", import.meta.url));
    const held = bot.slice(bot.indexOf('from("telegram_pending_writes").insert({\n        user_id: userId,\n        chat_id: chatId,'));
    assertStringIncludes(held.slice(0, held.indexOf("}).select(")), "for_person");
  },
});
