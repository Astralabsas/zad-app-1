import { assert, assertEquals } from "jsr:@std/assert@1";
import type { AskRow } from "./execAgentAsk.ts";
import { readYesToOffer } from "./familyQuestion.ts";
import { oneTrip, tripLine } from "./oneTrip.ts";
import { planText } from "./openPlan.ts";

const NAMES = ["كريم", "بدر", "سارة"];
let n = 0;
const row = (to: string, question: string, answer?: string): AskRow => ({
  id: `r${++n}`, status: answer ? "done" : "delivered", from_user_id: "k", to_user_id: to, family_id: "f", created_at: "2026-12-28T10:00:00Z",
  payload: { question, answer, free: true, from_alias: "كريم", to_alias: to },
});
const trip = (...rows: AskRow[]) => oneTrip(rows, NAMES, (id) => id === "ياسين");
const pharmacy = () => row("بدر", "تقدر تروح الصيدلية؟", "أيوه");
const bread = () => row("سارة", "تقدر تجيب العيش؟", "مش هقدر");

Deno.test("the one already going is offered what nobody has, Egyptian and Gulf", () => {
  assertEquals(trip(pharmacy(), bread()), { name: "بدر", going: "الصيدلية", also: "العيش" });
  assertEquals(trip(row("بدر", "تقدر تجيب الدوا؟", "ابشر"), row("سارة", "تقدرين تشترين الخبز؟", "ما أقدر"))?.also, "الخبز");
  assertEquals(trip(row("بدر", "تقدر تجيب الدوا والعيش؟", "أيوه الدوا"))?.also, "العيش");
});

Deno.test("no offer", () => {
  const cases: Record<string, AskRow[]> = {
    "nobody agreed": [row("بدر", "تقدر تروح الصيدلية؟"), bread()],
    "already done": [{ ...pharmacy(), payload: { ...pharmacy().payload, notes: [{ parts: [0], at: "2026-12-28T11:00:00Z", by: "بدر", name: "بدر", did: "رحت" }] } } as AskRow, bread()],
    "medicine": [row("بدر", "تقدر تجيب العيش؟", "أيوه"), row("سارة", "تقدر تجيب دوا ماما؟", "لأ")],
    "urgent": [pharmacy(), row("سارة", "تقدر تجيب العيش دلوقتي؟", "لأ")],
    "cooking": [pharmacy(), row("سارة", "تقدر تطبخ الرز؟", "لأ")],
    "technician": [pharmacy(), row("سارة", "تقدر تستنى الفني؟", "لأ")],
    "paying": [pharmacy(), row("سارة", "تقدر تدفع النت؟", "لأ")],
    "a lift": [pharmacy(), row("سارة", "تقدر توصل ماما للدكتور؟", "لأ")],
    "bringing a person": [pharmacy(), row("سارة", "تقدر تجيب العيال من المدرسة؟", "لأ")],
    "going is not a shop": [row("بدر", "تقدر تروح المدرسة؟", "أيوه"), bread()],
    "they said no to it": [pharmacy(), row("بدر", "تقدر تجيب العيش؟", "لأ")],
    "somebody is still thinking": [pharmacy(), row("سارة", "تقدر تجيب العيش؟")],
    "a hurry": [row("بدر", "تقدر تجيب الدوا قبل الساعة ١؟", "أيوه"), bread()],
    "a child": [row("ياسين", "تقدر تروح الصيدلية؟", "أيوه"), bread()],
    "asker took bread, not offered to another": [
      pharmacy(),
      { ...bread(), payload: { ...bread().payload, notes: [{ by: "k", name: "كريم", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: true } }] } } as AskRow,
    ],
    "asker took bread, not offered back to old holder": [
      pharmacy(),
      { ...row("بدر", "تقدر تجيب العيش؟", "مش هقدر"), payload: { ...row("بدر", "تقدر تجيب العيش؟", "مش هقدر").payload, notes: [{ by: "k", name: "كريم", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: true } }] } } as AskRow,
    ],
    "asker took pharmacy trip, old holder is not going": [
      { ...pharmacy(), payload: { ...pharmacy().payload, notes: [{ by: "k", name: "كريم", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: true } }] } } as AskRow,
      bread(),
    ],
    "another member took bread, not offered to old holder": [
      pharmacy(),
      { ...row("بدر", "تقدر تجيب العيش؟", "مش هقدر"), payload: { ...row("بدر", "تقدر تجيب العيش؟", "مش هقدر").payload, notes: [{ by: "سما", name: "سما", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: true } }] } } as AskRow,
      row("سما", "تقدر تجيب العيش؟", "أيوه"),
    ],
    "two-part row with bread taken over is not offered back to old holder": [
      { ...row("بدر", "تقدر تجيب الدوا والعيش؟", "أيوه الدوا"), payload: { ...row("بدر", "تقدر تجيب الدوا والعيش؟", "أيوه الدوا").payload, notes: [{ by: "سما", name: "سما", at: "2026-12-28T10:30:00Z", handed: { parts: [1], all: false } }] } } as AskRow,
      row("سما", "تجيب العيش", "أيوه"),
    ],
    "asker took bread even with a duplicate refused ask": [
      pharmacy(),
      { ...bread(), payload: { ...bread().payload, notes: [{ by: "k", name: "كريم", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: true } }] } } as AskRow,
      row("وليد", "تقدر تجيب عيش بلدي؟", "لأ"),
    ],
    "unanswered second half after first half handed is still pending": [
      pharmacy(),
      { ...row("سارة", "تقدر تجيب البطارية والعيش؟"), payload: { ...row("سارة", "تقدر تجيب البطارية والعيش؟").payload, notes: [{ by: "سما", name: "سما", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: false } }] } } as AskRow,
      row("سما", "تجيب البطارية", "أيوه"),
    ],
  };
  assertEquals(oneTrip([pharmacy(), bread()], NAMES, () => false, () => true), null, "that trip is long over");
  for (const [name, rows] of Object.entries(cases)) assertEquals(trip(...rows), null, name);
  // First half taken off a refused two-part row still leaves the open second half offerable (inheriting its verb).
  const split = { ...row("سارة", "تقدر تجيب البطارية والعيش؟", "لأ"), payload: { ...row("سارة", "تقدر تجيب البطارية والعيش؟", "لأ").payload, notes: [{ by: "سما", name: "سما", at: "2026-12-28T10:30:00Z", handed: { parts: [0], all: false } }] } } as AskRow;
  assertEquals(trip(pharmacy(), split, row("سما", "تجيب البطارية", "أيوه")), { name: "بدر", going: "الصيدلية", also: "العيش" });
});

Deno.test("the plan ends with the offer, and «آه» sends it", () => {
  const line = tripLine(trip(pharmacy(), bread())!);
  assertEquals(line, "مشوار الصيدلية على بدر. أسأل بدر: «تقدر تجيب العيش في نفس المشوار؟»؟");
  const text = planText({ day: null, money: false }, { now: [], done: [], set: ["x"], left: [], spent: 0, cash: null, currency: "EGP", trip: line }, "2026-12-28")!;
  assert(text.endsWith(line), text);
  const ask = readYesToOffer("آه", text, (name) => name === "بدر" ? "b" : undefined);
  assertEquals([ask?.to, ask?.text], [[{ id: "b", name: "بدر" }], "تقدر تجيب العيش في نفس المشوار؟"]);
});
