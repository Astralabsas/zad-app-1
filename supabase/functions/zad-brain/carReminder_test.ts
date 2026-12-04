import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type CarState, carReminderLines, deliverCarReminder } from "./carReminder.ts";
import { agentTaskNotice, postponeForQuietHours } from "./shared.ts";

const task = (over: Partial<CarState["tasks"][number]>): CarState["tasks"][number] => ({
  id: "t", task: "oil", due_date: null, date_state: null, due_km: null, km_left: null, km_state: null, ...over,
});
const car = (tasks: CarState["tasks"], over: Partial<CarState> = {}): CarState => ({
  id: "c", name: "كورولا", odometer_km: 54700, odometer_date: "2026-12-01", tasks, ...over,
});

Deno.test("a km reminder names the customer's reading and its date", () => {
  const [line] = carReminderLines([car([task({ due_km: 55000, km_left: 300, km_state: "soon" })])]);
  assertStringIncludes(line, "فاضل 300 كم على 55000 كم");
  assertStringIncludes(line, "آخر قراءة عداد سجلتها 54700 كم (يوم 2026-12-01)");
});

Deno.test("a date reminder states the stored date, and unknown or far items say nothing", () => {
  assertEquals(
    carReminderLines([car([
      task({ task: "insurance", due_date: "2026-12-10", date_state: "soon" }),
      task({ task: "licence", due_date: "2027-06-01", date_state: "ok" }),
      task({ task: "battery" }),
    ])]),
    ["• التأمين - «كورولا»: بينتهي يوم 2026-12-10."],
  );
  assertEquals(carReminderLines([car([task({ km_state: "soon", due_km: 1, km_left: 1 })], { odometer_km: null })]), []);
});

Deno.test("nothing due at send time cancels the task and sends nothing", async () => {
  const updates: Array<Record<string, unknown>> = [];
  const sb = {
    rpc: () => Promise.resolve({ data: { cars: [car([task({})])] }, error: null }),
    from: () => ({ update: (row: Record<string, unknown>) => ({ eq: () => (updates.push(row), Promise.resolve({ error: null })) }) }),
  };
  const never = () => Promise.reject(new Error("must not push"));
  // deno-lint-ignore no-explicit-any
  assertEquals(await deliverCarReminder(sb as any, { id: "1", user_id: "u" }, { pushDevice: never, pushTelegram: never }), "skipped");
  assertEquals(updates[0].status, "cancelled");
});

Deno.test("car_reminder is a proactive initiative and waits out the quiet hours", () => {
  assertEquals(agentTaskNotice("car_reminder"), { title: "زاد بيفكّرك بالعربية", proactive: true, voice: false });
  // 01:00 UTC = 03:00 القاهرة
  assert(postponeForQuietHours("car_reminder", "Africa/Cairo", Date.parse("2026-12-03T01:00:00Z")));
});

Deno.test("the hourly scan calls the car stage", async () => {
  const sql = await Deno.readTextFile(new URL("../../migrations/20261204120000_car_maintenance.sql", import.meta.url));
  assertStringIncludes(sql.slice(sql.indexOf("function public.agent_proactive_scan()")), "'predicted_shortage', 'car_reminder'];");
});
