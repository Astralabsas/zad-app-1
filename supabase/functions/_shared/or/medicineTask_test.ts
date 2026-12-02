import { assert, assertEquals } from "jsr:@std/assert@1";
import { DEFAULT_QUIET } from "../../zad-brain/shared.ts";
import {
  civilDateIn,
  DAILY_TASK_BUDGET,
  medicineTaskDedupeKey,
  medicineTaskLine,
  medicineTaskMessage,
  planMedicineTasks,
  type TaskCandidate,
} from "./medicineTask.ts";

const cand = (id: string, name: string, rem: number | null, per: number | null, o: Partial<TaskCandidate> = {}): TaskCandidate => ({
  item_id: id, item_name: name, remaining_quantity: rem, daily_dose_count: per, units_per_dose: 1,
  responsible_user: "dad", self_managed: false, person: "حمزة", sent_today: 0, tz: "Africa/Cairo", localHour: 12,
  quiet: DEFAULT_QUIET, today: "2026-12-02", ...o,
});

Deno.test("not short, no schedule, no balance: no task", () => {
  assertEquals(medicineTaskLine(cand("a", "x", 90, 1)), null);
  assertEquals(medicineTaskLine(cand("a", "x", 3, 0)), null);
  assertEquals(medicineTaskLine(cand("a", "x", null, 1)), null);
});

Deno.test("days left and suggested month supply come from dose and units", () => {
  const l = medicineTaskLine(cand("a", "فنتولين", 7, 2))!;
  assertEquals(l.daysLeft, 3);
  assertEquals(l.suggestedQty, 60);
  const none = medicineTaskLine(cand("a", "x", 1, 2))!;
  assertEquals(none.daysLeft, 0);
});

Deno.test("one task a day per person: the nearest runs out first, the rest wait", () => {
  const plan = planMedicineTasks([cand("a", "ا", 8, 2), cand("b", "ب", 6, 2), cand("c", "ج", 4, 2)]);
  assertEquals(plan.map((p) => p.candidate.item_id), ["c"]);
});

Deno.test("today's nudge already sent: nothing more, except what runs out today", () => {
  const sent = { sent_today: 1 };
  assertEquals(planMedicineTasks([cand("a", "ا", 4, 2, sent)]).length, 0);
  const crit = planMedicineTasks([cand("a", "ا", 4, 2, sent), cand("b", "ب", 1, 2, sent)]);
  assertEquals(crit.map((p) => p.candidate.item_id), ["b"]);
  assert(DAILY_TASK_BUDGET >= 2);
});

Deno.test("each responsible person has their own budget", () => {
  const plan = planMedicineTasks([cand("a", "ا", 4, 2), cand("b", "ب", 4, 2, { responsible_user: "mom" })]);
  assertEquals(plan.map((p) => p.candidate.item_id).sort(), ["a", "b"]);
});

Deno.test("quiet hours: no new task at night", () => {
  assertEquals(planMedicineTasks([cand("a", "ا", 4, 2, { localHour: 3 })]).length, 0);
});

Deno.test("message proposes in plain words, names the pharmacy only when known, no emoji", () => {
  const l = medicineTaskLine(cand("a", "فنتولين", 7, 2))!;
  const withShop = medicineTaskMessage(l, [{ name: "صيدلية النور", meters: 250 }]);
  assert(withShop.includes("فنتولين (حمزة) هيخلص بعد 3 يوم."));
  assert(withShop.includes("أقرب صيدلية: صيدلية النور على بعد 250 متر."));
  assert(withShop.includes("اقبل المهمة"));
  const noShop = medicineTaskMessage(l, []);
  assert(!noShop.includes("أقرب صيدلية"));
  assert(!/\p{Extended_Pictographic}/u.test(withShop));
  const own = medicineTaskMessage(medicineTaskLine(cand("a", "ضغط", 0, 1, { self_managed: true, person: "ماما" }))!, []);
  assert(own.includes("ضغط (ماما) هيخلص النهارده."));
  assert(own.includes("ضفتها في مهامك"));
});

Deno.test("civil date follows the person's timezone, dedupe key is per item per day", () => {
  assertEquals(civilDateIn("Pacific/Kiritimati", Date.parse("2026-12-02T12:00:00Z")), "2026-12-03");
  assertEquals(civilDateIn("nowhere/none", Date.parse("2026-12-02T12:00:00Z")), "2026-12-02");
  assertEquals(medicineTaskDedupeKey("i1", "2026-12-02"), "pharmacy_task:i1:2026-12-02");
});
