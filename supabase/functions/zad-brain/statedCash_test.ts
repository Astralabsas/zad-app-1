import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { cashLeftNote } from "./cashLeft.ts";
import { runTool } from "./index.ts";
import { statedCash, statedCashCard } from "./statedCash.ts";
import { freshContext } from "./validators.ts";

const HEARD: Array<[string, number]> = [
  ["التلاجة عطلت من ساعتين، والفني بيقول مش هييجي غير يوم الاتنين. ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١. نعمل إيه؟", 2400],
  ["الفني قال التصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١. أعمل إيه؟", 2400],
  ["معايا ٥٠٠", 500],
  ["معي 300 ريال بس", 300],
  ["أنا معايا دلوقتي 1,200 جنيه كاش", 1200],
  ["عندي ٧٠٠ جنيه لآخر الشهر", 700],
  ["عندي كاش ٩٠٠", 900],
  ["فاضل معايا ٣٥٠", 350],
  ["باقي معايا ٨٠ جنيه ومش عارف أكمل الشهر", 80],
  ["فاضلي ١٥٠ج لحد القبض", 150],
  ["معايا ٣ آلاف لحد المرتب", 3000],
  ["معايا ألفين", 2000],
  ["معايا ٢٠ جنيه", 20],
  ["لو سمحت سجل، معايا ٦٠٠ كاش", 600],
  ["معايا دلوقتي في المحفظة ٨٥٠", 850],
  ["معايا ٥٠٠ في المحفظة", 500],
  ["اتبقى معانا في الدرج 320", 320],
  ["اللي في ايدي كله الف وميتين جنيه", 1200],
  ["اللي ببوكي كلها 68 دينار", 68],
  ["صفى وياي الفين وسبع مية درهم", 2700],
  ["باقي معي ست مية ريال", 600],
  ["ويانا تلتمية ريال", 300],
  ["عندنا الحينه ١٦٠ دينار", 160],
  ["I have 400 left until payday", 400],
  ["I've got 250 EGP in cash, what should I cook?", 250],
];

const NOT_HEARD = [
  "معايا ٢٤٠٠؟",
  "معايا ٢٤٠٠ تكفي لآخر الشهر؟",
  "لو معايا ٥٠٠٠ كنت غيرت التلاجة",
  "ياريت معايا ١٠٠٠ جنيه",
  "لما أقبض هيبقى معايا ٩٠٠٠",
  "كان معايا ٥٠٠ جنيه",
  "مش معايا ٥٠٠ جنيه",
  "مع أخويا ٥٠٠ جنيه",
  "فلوس أخويا معايا ٥٠٠ جنيه",
  "معايا ٥٠٠ جنيه أمانة",
  "معايا ٥٠٠ سلف من صاحبي",
  "عندي فاتورة ٣٠٠ جنيه",
  "عندي ٣٠٠ جنيه قسط",
  "معايا ٥٠٠٠ في البنك",
  "في حسابي معايا ٧٠٠",
  "عندي هدف ٥٠٠٠ جنيه",
  "عندي ٥٠",
  "عندي ٥٠ سنة",
  "معايا ٣ تذاكر",
  "معايا ٢ كيلو لحمة",
  "معايا ألف ونص",
  "التلاجة بـ٣٨٠٠ جنيه",
  "أنا قلتله معايا ٥٠٠",
  "عندي ٣ عيال",
  "معايا ٥ تذاكر",
  "عندنا ٣ ضيوف",
  "عندنا ٢٠٠ معزوم",
  "باقي ٥ ايام",
  "معانا ١٠ دقايق",
  "ويانا ٦٠ طالب",
  "اللي في الدرج ١٠٠ معلقة",
  "لو اللي في الدرج ٥٠٠ جنيه",
  "كان اللي في ايدي ٥٠٠",
  "ياريت معانا الف وميتين",
  "اللي ببوكي فلوس امي ٥٠٠",
  "اللي في ايدي كام بعد ال ٥٠٠",
  "معايا مية كتير",
  "معايا مية وعشرين درهم",
  "معايا ٥٠٠ في محفظة فودافون",
  "معايا ٥٠٠ في المحفظة الالكترونية",
  "بقى معايا ٧٠٠ في البنك",
  "الميزانية كانت معانا العام ١٥٠ دينار",
  "هيبقى معانا الفين",
  "I have 2 kids",
  "if I have 500 left I will go",
  "I have 900 left in the bank",
];

Deno.test("what the speaker has now is heard without a model", () => {
  for (const [sentence, amount] of HEARD) assertEquals(statedCash(sentence)?.amount, amount, sentence);
});

Deno.test("questions, wishes, prices, debts, banks and other people's money are not", () => {
  for (const sentence of NOT_HEARD) assertEquals(statedCash(sentence), null, sentence);
});

Deno.test("a bare number counts only as the answer to the cash question", () => {
  assertEquals(statedCash("٣٠٠ جنيه", "اتسجلت — كام فاضل معاك كاش فعلاً؟")?.amount, 300);
  assertEquals(statedCash("مفيش خالص، 0", "كم فاضل معاك كاش فعلاً؟"), null);
  assertEquals(statedCash("٣٠٠", "عايز كام واحدة؟"), null);
});

type Chat = { text: string };
function fakeDb(balance: number | null, chat: Chat[] = []) {
  let like = "";
  const b: any = {
    select: () => b, eq: () => b, gte: () => b, limit: () => b,
    ilike: (_c: string, v: string) => (like = v.slice(1, -1), b),
    then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: chat.filter((t) => t.text.includes(like)), error: null }).then(ok),
  };
  return { from: () => b, rpc: () => Promise.resolve({ data: balance, error: null }) } as any;
}
const turn = { previousReply: "", cards: 0, tools: [] as string[], dialect: () => Promise.resolve("EG" as const) };

Deno.test("one card when the books differ by more than the tolerance", async () => {
  const card = await statedCashCard(fakeDb(0), "u1", "معايا ٢٤٠٠", turn);
  assertEquals(card, { tool: "reconcile_cash_balance", input: { reported_amount: 2400 }, summary: "أسجّل إن معاك 2400 كاش دلوقتي؟" });
  assertEquals(await statedCashCard(fakeDb(2390), "u1", "معايا ٢٤٠٠", turn), null);
  assert(await statedCashCard(fakeDb(2300), "u1", "معايا ٢٤٠٠", turn));
  assertEquals(await statedCashCard(fakeDb(null), "u1", "معايا ٢٤٠٠", turn), null);
});

Deno.test("no card beside another card, the family day, or a payment of the same turn", async () => {
  assertEquals(await statedCashCard(fakeDb(0), "u1", "معايا ٥٠٠", { ...turn, cards: 1 }), null);
  assertEquals(await statedCashCard(fakeDb(0), "u1", "معايا ٥٠٠", { ...turn, tools: ["plan_family_day"] }), null);
  assertEquals(await statedCashCard(fakeDb(0), "u1", "معايا ٥٠٠ ودفعت ١٠٠", { ...turn, tools: ["log_cash_spend"] }), null);
  assert(await statedCashCard(fakeDb(0), "u1", "دفعت ١٠٠ وفاضل معايا ٥٠٠", { ...turn, tools: ["log_cash_spend"] }));
});

Deno.test("the same amount is offered once a day, another amount again", async () => {
  const offered = [{ text: "تمام\nمستني تأكيد: أسجّل إن معاك 2400 كاش دلوقتي؟" }];
  assertEquals(await statedCashCard(fakeDb(0, offered), "u1", "معايا ٢٤٠٠", turn), null);
  assert(await statedCashCard(fakeDb(0, offered), "u1", "معايا ٢٠٠٠", turn));
});

Deno.test("the card speaks the customer's language", async () => {
  const gulf = await statedCashCard(fakeDb(0), "u1", "معي 300", { ...turn, dialect: () => Promise.resolve("SA" as const) });
  assertEquals(gulf?.summary, inDialect("أسجّل إن معاك 300 كاش دلوقتي؟", "SA"));
  assert(!gulf!.summary.includes("دلوقتي"));
  assertEquals((await statedCashCard(fakeDb(0), "u1", "I have 300 left", turn))?.summary, "Record that you have 300 in cash now?");
  assertStringIncludes((await statedCashCard(fakeDb(0), "u1", "معايا 300", { ...turn, language: "tr" }))!.summary, "kaydedeyim");
});

Deno.test("a negative pocket is asked about, never shown", async () => {
  assertEquals(await cashLeftNote(fakeDb(0), "u1", -1200), " — كام فاضل معاك كاش فعلاً؟");
  assertEquals(await cashLeftNote(fakeDb(-1200), "u1"), " — كام فاضل معاك كاش فعلاً؟");
  assertEquals(await cashLeftNote(fakeDb(0), "u1", 0), " — فاضل معاك 0 كاش");
  assertStringIncludes(inDialect(await cashLeftNote(fakeDb(-5), "u1"), "SA"), "كم باقي معك");
  assertEquals(statedCash("200", await cashLeftNote(fakeDb(-5), "u1").then((t) => inDialect(t, "SA")))?.amount, 200);
});

// The press: both the app button and the Telegram one reach agent_confirm, which runs this.
Deno.test("pressing the card writes one correction through the door, from the app and from Telegram", async () => {
  for (const source of ["confirm", "telegram"] as const) {
    const intents: any[] = [];
    const b: any = new Proxy({}, {
      get: (_t, k) => k === "then" ? (ok: (v: unknown) => unknown) => Promise.resolve({ data: null, error: null }).then(ok) : () => b,
    });
    const sb = {
      from: () => b,
      rpc: (fn: string, args: any) => {
        if (fn === "zad_cash_balance") return Promise.resolve({ data: 0, error: null });
        if (fn === "zad_commit_intent") intents.push(args.p_intent);
        return Promise.resolve({ data: fn === "zad_commit_intent" ? { ok: true, row_id: "t1", payload: {} } : null, error: null });
      },
    } as any;
    const out = await runTool(sb, "u1", "reconcile_cash_balance", { reported_amount: 2400 }, {}, freshContext("u1"), { source, runId: null, eventKey: "k1" });
    assertEquals(intents.map((i) => [i.kind, i.payload.amount, i.payload.transfer_to]), [["money.logged", 2400, "cash"]]);
    assert(!out.startsWith("مرفوض"), out);
  }
});
