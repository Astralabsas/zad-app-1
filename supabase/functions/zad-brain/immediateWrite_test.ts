// F4: طلب العميل الصريح يتنفذ فوراً بـ«ارجع فيه»؛ المشكوك فيه بكارت تأكيد.
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  asksToChange, claimsMoneyDone, customerText, type ImmediateRequest, messageAmounts, newImmediateState, receiptSummary,
  runsImmediately,
} from "./immediateWrite.ts";
import { recordAction } from "./audit.ts";
import { executeTool } from "./index.ts";
import { freshContext } from "./validators.ts";

const recent = [{ id: "t1", title: "قهوة", amount: 50 }, { id: "t2", title: "عيش", amount: 20 }];
const run = (tool: string, message: string, input: Record<string, unknown>, extra: Partial<ImmediateRequest> = {}) =>
  runsImmediately({ tool, message, input, recent, ...extra }, newImmediateState());

Deno.test("an explicit add, edit, delete or balance request runs now", () => {
  assert(run("log_transaction", "صرفت 50 قهوة", { amount: 50 }));
  assert(run("log_transaction", "حلاقة ٨٠", { amount: 80 }));
  assert(run("log_transaction", "سجل مصروف 14,500 إيجار", { amount: 14500 }));
  assert(run("delete_transaction", "امسح مصروف القهوة", { transaction_id: "t1" }));
  assert(run("delete_transaction", "ممكن تمسح الـ 20؟", { transaction_id: "t2" }));
  assert(run("update_transaction", "عدل القهوة خليها 60", { transaction_id: "t1", amount: 60 }));
  assert(run("update_transaction", "الـ50 دي مش مصروف دي دخل", { transaction_id: "t1", txn_kind: "income" }));
  assert(run("set_monthly_limit", "خلي ميزانيتي 9000", { monthly_limit: 9000 }));
  assert(run("set_monthly_limit", "معايا 3000 الشهر ده", { monthly_limit: 3000 }));
});

Deno.test("bulk delete keeps the card", () => {
  assert(!run("delete_transaction", "امسح كل المصاريف", { transaction_id: "t1" }));
  assert(!run("delete_transaction", "امسح مصاريف النهارده", { transaction_id: "t1" }));
  assert(!run("delete_transaction", "امسح القهوة والعيش", { transaction_id: "t1" }, { deletesInRound: 2 }));
  const state = newImmediateState();
  const req = { tool: "delete_transaction", message: "امسح القهوة", input: { transaction_id: "t1" }, recent };
  assert(runsImmediately(req, state));
  assert(!runsImmediately(req, state), "a second delete in the same turn waits for a yes");
});

Deno.test("bank notices, forwarded text and injected blocks keep the card", () => {
  assert(!run("log_transaction", "ده مصروف/سحب. الإشعار: تم خصم 200 من بطاقتك", { amount: 200 }));
  assert(!run("log_transaction", "تم خصم 200 جنيه، الرصيد المتاح 900", { amount: 200 }));
  assert(!run("log_transaction", "صرفت 50 قهوة", { amount: 50 }, { confirmWrites: true }));
  assert(!run("log_transaction", "=== بلوك ===\nصرفت 50", { amount: 50 }));
});

Deno.test("model initiative keeps the card: no request, a question, another amount, an amount used twice", () => {
  assert(!run("delete_transaction", "كام رصيدي؟", { transaction_id: "t1" }));
  assert(!run("delete_transaction", "ليه مسحت القهوة؟", { transaction_id: "t1" }));
  assert(!run("delete_transaction", "ماتمسحش القهوة", { transaction_id: "t1" }));
  assert(!run("delete_transaction", "امسح الـ 20", { transaction_id: "t1" }), "the model picked another row");
  assert(!run("log_transaction", "صرفت 50 قهوة", { amount: 500 }));
  assert(!run("log_transaction", "اخد قرض 50 ألف؟", { amount: 50000 }));
  assert(!run("log_transaction", "لو صرفت 500 يفضل كام", { amount: 500 }));
  assert(!run("log_transaction", "هشتري موبايل ب 20000", { amount: 20000 }));
  assert(!run("log_transaction", "نفسي في موبايل ب 9000", { amount: 9000 }));
  assert(!run("log_transaction", "المفروض ادفع 300", { amount: 300 }));
  assert(!run("set_monthly_limit", "ميزانيتي كام لو 9000؟", { monthly_limit: 9000 }));
  assert(!run("update_transaction", "صرفت 50 قهوة", { transaction_id: "t2", amount: 50 }));
  assert(!run("delete_transaction", "امسح اللبن من القايمة", { transaction_id: "t1" }), "not about money");
  assert(!run("update_transaction", "غير اسم ابني", { transaction_id: "t1", title: "ابني" }));
  assert(run("delete_transaction", "امسحه", { transaction_id: "t1" }));
  assert(run("update_transaction", "خليها 60", { transaction_id: "t1", amount: 60 }));
  const state = newImmediateState();
  const req = { tool: "log_transaction", message: "صرفت 50 قهوة", input: { amount: 50 } };
  assert(runsImmediately(req, state));
  assert(!runsImmediately(req, state));
});

Deno.test("what the undo cannot give back whole keeps the card", () => {
  assert(!run("log_transaction", "اشتريت لبن ب 40", { amount: 40, lines: [{ name: "لبن" }] }));
  assert(!run("log_transaction", "صرفت 50 قهوة", { amount: 50, allow_duplicate: true }));
  assert(!run("mark_subscription_paid", "دفعت النت 200", { title: "النت", amount: 200 }));
});

Deno.test("amounts, the channel's own text and the receipt line", () => {
  assertEquals(messageAmounts("صرفت ٢٠ ألف و ٢٧٫٥"), [20000, 27.5]);
  assertEquals(customerText("=== x ===\nامسح القهوة", "امسح القهوة"), "امسح القهوة");
  assertEquals(customerText("امسح القهوة", "صرفت 900"), "امسح القهوة", "not a suffix = ignored");
  assertEquals(receiptSummary("delete_transaction", "اتحذفت المعاملة", { transaction_id: "t1" }, recent, "EGP"),
    "اتحذفت المعاملة: «قهوة» (50 EGP)");
});

Deno.test("a done claim is recognised, a negation is not", () => {
  assert(claimsMoneyDone("تمام، عدلت المصروف"));
  assert(claimsMoneyDone("**تم التعديل**"));
  assert(claimsMoneyDone("مسحتهالك"));
  assert(!claimsMoneyDone("لسه ماعدلتش حاجة"));
  assert(!claimsMoneyDone("تحب أعدلها؟"));
  assert(asksToChange("عدل المصروف"));
  assert(!asksToChange("كام صرفت؟"));
});

type Row = Record<string, unknown>;
function fakeDb(row: Row) {
  const actions: Row[] = [];
  const selects: string[] = [];
  const from = (table: string) => {
    let single = false;
    const b: any = {
      select: (cols: string) => (selects.push(`${table}:${cols}`), b), eq: () => b, gte: () => b, order: () => b, limit: () => b,
      maybeSingle: () => ((single = true), b),
      insert: (v: Row) => (table === "agent_actions" ? actions.push(v) : 0, b),
      then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? row : [row], error: null }).then(ok),
    };
    return b;
  };
  const rpc = () => Promise.resolve({ data: { ok: true, row_id: "r1", payload: { after: { id: "r1" } } }, error: null });
  return { sb: { from, rpc } as any, actions, selects };
}

Deno.test("recordAction hands back the id the undo button needs", async () => {
  const { sb, actions } = fakeDb({});
  const recorded: string[] = [];
  await recordAction(sb, "u1", { source: "app_chat", recorded }, { tool: "log_transaction", input: {} });
  assertEquals(recorded.length, 1);
  assertEquals(actions[0].id, recorded[0]);
});

Deno.test("an edit and a balance change keep everything the undo has to put back", async () => {
  const { sb, selects } = fakeDb({ amount: 500, title: "x", txn_kind: "income", is_expense: false, monthly_limit: 1 });
  await executeTool(sb, "u1", "update_transaction", { transaction_id: "t1", txn_kind: "expense" }, {}, freshContext("u1"), { source: "app_chat", runId: "r" });
  await executeTool(sb, "u1", "set_monthly_limit", { monthly_limit: 9000 }, {}, freshContext("u1"), { source: "app_chat", runId: "r" });
  assert(selects.some((s) => s.startsWith("zad_transactions:") && s.includes("is_expense")), selects.join("|"));
  assert(selects.some((s) => s.startsWith("zad_users:") && s.includes("balance_anchored_at")), selects.join("|"));
});
