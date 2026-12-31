// «دفعته» / «لسه» under a bill reminder (billPaid.ts): the buttons, the 64-byte cap, whose bill it is, and once only.
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { paidRenewal } from "../zad-brain/appByVoice.ts";
import { BILL_LATER, billKeyboard, payloadBills, pressBill, rowsAfterBillPress } from "./billPaid.ts";

type Row = Record<string, unknown>;
const SUB = "11111111-1111-1111-1111-111111111111";
const RENT = "22222222-2222-2222-2222-222222222222";
const DUE = "2026-05-11";
const bills = [
  { kind: "subscription" as const, id: SUB, title: "Streamer", due: DUE },
  { kind: "obligation" as const, id: RENT, title: "Rent", due: DUE },
];

function fakeSb(tables: Record<string, Row[]>) {
  const sb = {
    from(table: string) {
      const rows = tables[table] ??= [];
      const filters: Array<[string, unknown]> = [];
      const q = {
        select: () => q,
        eq: (k: string, v: unknown) => (filters.push([k, v]), q),
        maybeSingle: () => Promise.resolve({ data: rows.find((r) => filters.every(([k, v]) => r[k] === v)) ?? null, error: null }),
        upsert: (row: Row) => ({
          select: () => {
            const dup = rows.some((r) => ["job", "user_id", "ref", "day"].every((k) => r[k] === row[k]));
            if (!dup) rows.push(row);
            return Promise.resolve({ data: dup ? [] : [row], error: null });
          },
        }),
      };
      return q;
    },
  };
  return sb as unknown as SupabaseClient;
}

const world = () => ({
  zad_subscriptions: [{ id: SUB, user_id: "u1", title: "Streamer", amount: 45, is_active: true, renewal_date: DUE }] as Row[],
  zad_obligations: [{ id: RENT, user_id: "u1", title: "Rent", amount: 3500, active: true, kind: "rent" }] as Row[],
  zad_job_sends: [] as Row[],
});

function recorder(ok = true, summary = "recorded") {
  const calls: Array<{ user: string; tool: string; input: Row; eventId: string }> = [];
  return {
    calls,
    confirm: (user: string, tool: string, input: Row, eventId: string) => (calls.push({ user, tool, input, eventId }), Promise.resolve({ ok, summary })),
  };
}

Deno.test("keyboard: one bill is «دفعته» + «لسه», two bills are named, per dialect, under 64 bytes", () => {
  assertEquals(billKeyboard(bills.slice(0, 1), "EG").map((r) => r.map((b) => b.text)), [["دفعته"], ["لسه"]]);
  const two = billKeyboard(bills, "EG");
  assertEquals(two.map((r) => r.map((b) => b.text)), [["دفعته: Streamer"], ["دفعته: Rent"], ["لسه"]]);
  for (const b of two.flat()) assert(new TextEncoder().encode(b.callback_data!).length <= 64, b.callback_data);
  assertEquals(billKeyboard(bills.slice(0, 1), "SA")[1][0].text, "مو بعد");
  assertEquals(billKeyboard(bills.slice(0, 1), "EN").flat().map((b) => b.text), ["Paid", "Not yet"]);
  assertEquals(billKeyboard(bills.slice(0, 1), "TR").flat().map((b) => b.text), ["Ödedim", "Henüz değil"]);
  assertEquals(billKeyboard([], "EG"), []);
});

Deno.test("payload and remaining rows: only well-formed bills; a press removes its bill, «لسه» removes all, the mute row stays", () => {
  assertEquals(payloadBills([...bills, null, { kind: "x", id: SUB, title: "a", due: DUE }, { ...bills[0], id: "nope" }]), bills);
  assertEquals(payloadBills("junk"), []);
  const mute = [{ text: "بلاش النوع ده", callback_data: `pd:${SUB.replace(/1/g, "3")}:n` }];
  const rows = [...billKeyboard(bills, "EG"), mute];
  const first = rowsAfterBillPress(rows, rows[0][0].callback_data!);
  assertEquals(first, rows.slice(1));
  assertEquals(rowsAfterBillPress(first, first[0][0].callback_data!), [mute]);
  assertEquals(rowsAfterBillPress(rows, BILL_LATER), [mute]);
});

Deno.test("parse: other callbacks are not bill buttons; «لسه» records and silences nothing", async () => {
  const t = world(), r = recorder();
  for (const data of ["b", `po:${SUB}`, `bp:x:${SUB}:${DUE}`, "bp:s:nope:2026-05-11"]) {
    assertEquals(await pressBill(fakeSb(t), "u1", data, "EG", r.confirm), null, data);
  }
  assertEquals(await pressBill(fakeSb(t), "u1", BILL_LATER, "EG", r.confirm), { reply: "تمام، ماسجلتش حاجة.", settled: true });
  assertEquals([r.calls.length, t.zad_job_sends.length], [0, 0]);
});

Deno.test("another user's id does nothing", async () => {
  const t = world(), r = recorder();
  for (const b of billKeyboard(bills, "EG").slice(0, 2)) {
    assertEquals(await pressBill(fakeSb(t), "u2", b[0].callback_data!, "EG", r.confirm), { reply: null, settled: false });
  }
  assertEquals(r.calls.length, 0);
});

Deno.test("subscription and obligation: the right tool once, a second press adds nothing, the stages are taken", async () => {
  const t = world(), r = recorder(), sb = fakeSb(t);
  const [[s], [o]] = billKeyboard(bills, "EG");
  assertEquals(await pressBill(sb, "u1", s.callback_data!, "EG", r.confirm), { reply: "تمام: recorded", settled: true });
  assertEquals(await pressBill(sb, "u1", o.callback_data!, "EG", r.confirm), { reply: "تمام: recorded", settled: true });
  for (const data of [s.callback_data!, o.callback_data!]) await pressBill(sb, "u1", data, "EG", r.confirm);
  assertEquals(r.calls, [
    { user: "u1", tool: "mark_subscription_paid", input: { title: "Streamer", amount: 45, due_date: DUE }, eventId: `tg-bill:s:${SUB}:${DUE}` },
    { user: "u1", tool: "log_transaction", input: { title: "Rent", amount: 3500, txn_kind: "expense", category: "الفواتير" }, eventId: `tg-bill:o:${RENT}:${DUE}` },
  ]);
  const taken = t.zad_job_sends.filter((x) => x.job === "subscription_alerts").map((x) => x.ref);
  for (const stage of ["ahead", "today", "passed"]) assert(taken.includes(`ob:${RENT}:${stage}`), stage);
});

Deno.test("a renewal already moved past the due date was paid elsewhere; a refusal is said and keeps the button", async () => {
  const t = world(), r = recorder(false, "مرفوض: فيه مصروف بنفس المبلغ. اسأل العميل.");
  const data = billKeyboard(bills, "EG")[0][0].callback_data!;
  assertEquals(await pressBill(fakeSb(t), "u1", data, "EG", r.confirm), { reply: "ماسجلتهاش: فيه مصروف بنفس المبلغ.", settled: false });
  assertEquals(t.zad_job_sends.length, 0);
  t.zad_subscriptions[0].renewal_date = "2026-06-11";
  assertEquals((await pressBill(fakeSb(t), "u1", data, "EG", r.confirm))?.settled, true);
  assertEquals(r.calls.length, 1);
});

Deno.test("no amount: nothing is recorded and the bot asks", async () => {
  const t = world(), r = recorder();
  t.zad_obligations[0].amount = 0;
  const out = await pressBill(fakeSb(t), "u1", billKeyboard(bills, "EG")[1][0].callback_data!, "EN", r.confirm);
  assert(out?.reply?.startsWith("How much did you pay for"), out?.reply ?? "");
  assertEquals(r.calls.length, 0);
});

Deno.test("paying a passed due date moves to the next one, without skipping a cycle", () => {
  assertEquals(paidRenewal({ title: "Streamer", renewal_date: "2026-05-09", billing_cycle: "MONTHLY" }, "2026-05-09").next, "2026-06-09");
});
