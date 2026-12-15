import { assert, assertEquals } from "jsr:@std/assert@1";
import { eventsFromRows, priorityPlanEnabled, PRIORITY_PLAN_INTENT } from "./priorityPlanTool.ts";
import { priorityPlan } from "../_shared/priorityPlan.ts";

Deno.test("flag off by default, on only with 1", () => {
  Deno.env.delete("ZAD_PRIORITY_PLAN");
  assert(!priorityPlanEnabled());
  Deno.env.set("ZAD_PRIORITY_PLAN", "1");
  assert(priorityPlanEnabled());
  Deno.env.delete("ZAD_PRIORITY_PLAN");
});

Deno.test("intent matches clash talk only", () => {
  assert(PRIORITY_PLAN_INTENT.test("عندي تعارض في المواعيد"));
  assert(PRIORITY_PLAN_INTENT.test("ميعاد الدكتور مع الامتحان"));
  assert(!PRIORITY_PLAN_INTENT.test("اشتريت لبن"));
});

Deno.test("rows map to events and clash is planned, with no Egyptian wording", () => {
  const ev = eventsFromRows(
    [{ id: "1", title: "دكتور الأسنان", starts_at: "2026-12-16T08:00:00Z", kind: "doctor", for_person: "سارة" },
     { id: "2", title: "امتحان", starts_at: "2026-12-16T08:30:00Z", kind: "school_exam", for_person: "سارة" },
     { id: "x", title: "بايظ", starts_at: "nope" }],
    [{ id: "9", scheduled_at: "2026-12-17T08:00:00Z", status: "pending" }, { id: "8", scheduled_at: "2026-12-17T09:00:00Z", status: "taken" }],
  );
  assertEquals(ev.map((e) => e.id), ["a:1", "a:2", "d:9"]);
  assertEquals(ev[0].kind, "health");
  assertEquals(ev[1].movable, false);
  const p = priorityPlan(ev);
  assertEquals(p.move, [{ id: "a:1", reason: "امتحان لا يتأجل" }]);
  assert(!/مايتأجلش|هنأجل|مفيش/.test(JSON.stringify(p)));
});
