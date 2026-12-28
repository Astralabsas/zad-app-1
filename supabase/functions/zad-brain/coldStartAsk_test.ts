import { assert, assertEquals } from "jsr:@std/assert@1";
import { DIALECTS } from "../_shared/dialect.ts";
import { coldStartFor } from "./awareBrain.ts";
import {
  askedColdStartIn,
  COLD_START_KEYS,
  COLD_START_QUESTIONS,
  coldStartKeyFor,
  type ColdStartTurn,
  loadColdStartAsked,
  withColdStartQuestion,
} from "./coldStartAsk.ts";

/** zad_cold_start_asks in memory, with the primary key (user_id, key). */
function fakeSb(opts: { failInsert?: boolean; failRead?: boolean } = {}) {
  const rows: Array<{ user_id: string; key: string }> = [];
  return {
    rows,
    from(_table: string) {
      return {
        select: () => ({
          eq: (_c: string, user: string) =>
            Promise.resolve(
              opts.failRead ? { data: null, error: { message: "down" } } : { data: rows.filter((r) => r.user_id === user), error: null },
            ),
        }),
        insert: (row: { user_id: string; key: string }) => {
          if (opts.failInsert) return Promise.resolve({ error: { message: "down" } });
          if (rows.some((r) => r.user_id === row.user_id && r.key === row.key)) return Promise.resolve({ error: { code: "23505" } });
          rows.push(row);
          return Promise.resolve({ error: null });
        },
      };
    },
  };
}

const turn = (over: Partial<ColdStartTurn> = {}): ColdStartTurn => ({
  ask: ["income_source", "pay_day"],
  message: "صرفت ٥٠ على القهوة",
  reply: "تمام، سجلتها.",
  voice: false,
  proposals: 0,
  synthetic: false,
  support: false,
  child: false,
  crisis: false,
  tools: [],
  ...over,
});

Deno.test("every dialect has both fixed questions", () => {
  for (const code of Object.keys(DIALECTS)) {
    for (const key of COLD_START_KEYS) {
      const q = COLD_START_QUESTIONS[code as keyof typeof DIALECTS][key];
      assert(q.length > 20, `${code}.${key}`);
      assert(askedColdStartIn(`تمام.\n\n${q}`), `${code}.${key}`);
    }
  }
  assertEquals(askedColdStartIn("تمام، سجلتها."), false);
});

Deno.test("two questions across conversations, never a third, each key once", async () => {
  const sb = fakeSb();
  const sent: string[] = [];
  for (let i = 0; i < 4; i++) {
    // what the next turn's snapshot computes from the stored rows
    const plan = coldStartFor(["income_source", "pay_day"], 0, await loadColdStartAsked(sb, "u"));
    sent.push(await withColdStartQuestion(sb, "u", "EG", turn({ ask: plan.ask })));
  }
  assertEquals(sent[0], `تمام، سجلتها.\n\n${COLD_START_QUESTIONS.EG.income_source}`);
  assertEquals(sent[1], `تمام، سجلتها.\n\n${COLD_START_QUESTIONS.EG.pay_day}`);
  assertEquals(sent.slice(2), ["تمام، سجلتها.", "تمام، سجلتها."]);
  assertEquals(sb.rows.map((r) => r.key), ["income_source", "pay_day"]);
  // a stale snapshot still cannot ask twice: the insert is refused
  assertEquals(await withColdStartQuestion(sb, "u", "EG", turn()), "تمام، سجلتها.");
});

Deno.test("record failure means no question; unreadable record means no question", async () => {
  assertEquals(await withColdStartQuestion(fakeSb({ failInsert: true }), "u", "EN", turn()), "تمام، سجلتها.");
  const asked = await loadColdStartAsked(fakeSb({ failRead: true }), "u");
  assertEquals(asked, null);
  assertEquals(coldStartFor(["income_source", "pay_day"], 0, asked).ask, []);
});

Deno.test("never on voice, confirmation card, crisis, emergency, synthetic, support, child, or a reply that already asks", async () => {
  const blocked: Array<Partial<ColdStartTurn>> = [
    { voice: true },
    { proposals: 1 },
    { crisis: true },
    { synthetic: true },
    { support: true },
    { child: true },
    { tools: ["emergency_card"] },
    { tools: ["set_life_circumstance"] },
    { message: "إبر أنسولين بو بدر لازم تتوفر قبل الغدا وماينفعش تتأجل" },
    { message: "دفتر السيارة ينتهي اليوم" },
    { message: "الدوا خلص" },
    { message: "الحقني، ابني في المستشفى" },
    { reply: "اتصل بالإسعاف على 123 حالاً." },
    { message: "there is a fire in the kitchen" },
    { reply: "كام المبلغ؟" },
    { reply: "How much was it?" },
    { reply: "  " },
    { ask: [] },
  ];
  for (const over of blocked) {
    const sb = fakeSb();
    assertEquals(coldStartKeyFor(turn(over)), null, JSON.stringify(over));
    assertEquals(await withColdStartQuestion(sb, "u", "EG", turn(over)), turn(over).reply);
    assertEquals(sb.rows.length, 0, "nothing recorded when nothing sent");
  }
  assertEquals(coldStartKeyFor(turn()), "income_source");
});

Deno.test("cold start ends once both are asked or known and two notifications seen", () => {
  assertEquals(coldStartFor(["income_source", "pay_day"], 2, ["income_source", "pay_day"]).active, false);
  assertEquals(coldStartFor(["pay_day"], 2, ["pay_day"]).active, false, "one known, one asked");
  assertEquals(coldStartFor(["income_source", "pay_day"], 1, ["income_source", "pay_day"]).active, true, "still silent learning");
  assertEquals(coldStartFor(["income_source", "pay_day"], 5, ["income_source"]).active, true);
});
