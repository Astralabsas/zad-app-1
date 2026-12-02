import { assertEquals } from "jsr:@std/assert@1";
import { runMedicineTasks, type TaskRow } from "./medicineTasks.ts";

const NOW = Date.parse("2026-12-02T12:00:00Z");
const row = (id: string, rem: number, o: Partial<TaskRow> = {}): TaskRow => ({
  item_id: id, item_name: `دوا ${id}`, remaining_quantity: rem, daily_dose_count: 2, units_per_dose: 1, family_id: "f",
  responsible_user: "dad", self_managed: false, person: "حمزة", tz: "Africa/Cairo", sleep_bed: null, sleep_wake: null,
  sent_today: 0, lat: 30.046, lon: 31.239, ...o,
});

function fakes() {
  const opened: { id: string; meta: Record<string, unknown>; msg: string }[] = [];
  const pushed: { user: string; key: string }[] = [];
  return {
    opened, pushed,
    deps: {
      nowMs: NOW,
      nearby: () => Promise.resolve([{ name: "صيدلية النور", lat: 30.047, lon: 31.239 }, { name: "بعيدة", lat: 30.2, lon: 31.4 }]),
      open: (id: string, meta: Record<string, unknown>, msg: string) => {
        opened.push({ id, meta, msg });
        return Promise.resolve({ ok: true });
      },
      push: (user: string, _t: string, _m: string, key: string) => {
        pushed.push({ user, key });
        return Promise.resolve();
      },
    },
  };
}

Deno.test("a short medicine opens one task with the nearest pharmacies and pings the guardian once", async () => {
  const f = fakes();
  const stats = await runMedicineTasks([row("a", 4), row("b", 2)], f.deps);
  assertEquals(stats.task_opened, 1);
  assertEquals(f.opened.map((o) => o.id), ["b"]);
  assertEquals(f.opened[0].meta.days_left, 1);
  assertEquals(f.opened[0].meta.suggested_qty, 60);
  const places = f.opened[0].meta.pharmacies as { name: string; meters: number }[];
  assertEquals(places[0].name, "صيدلية النور");
  assertEquals(f.pushed, [{ user: "dad", key: "pharmacy_task:b:2026-12-02" }]);
});

Deno.test("no location: the task still opens, without a pharmacy", async () => {
  const f = fakes();
  await runMedicineTasks([row("a", 2, { lat: null, lon: null })], f.deps);
  assertEquals(f.opened[0].meta.pharmacies, []);
  assertEquals(f.opened[0].msg.includes("أقرب صيدلية"), false);
});

Deno.test("self managed: opened, but no second ping (E10 already told them)", async () => {
  const f = fakes();
  await runMedicineTasks([row("a", 2, { self_managed: true })], f.deps);
  assertEquals(f.opened.length, 1);
  assertEquals(f.pushed.length, 0);
});

Deno.test("budget spent today, or a duplicate: nothing opened / nothing pushed", async () => {
  const f = fakes();
  assertEquals((await runMedicineTasks([row("a", 4, { sent_today: 1 })], f.deps)).task_opened, 0);
  const dup = fakes();
  dup.deps.open = () => Promise.resolve({ ok: true, duplicate: true });
  const stats = await runMedicineTasks([row("a", 4)], dup.deps);
  assertEquals(stats.task_duplicate, 1);
  assertEquals(dup.pushed.length, 0);
});

Deno.test("a failing open is counted and does not stop the others", async () => {
  const f = fakes();
  let n = 0;
  f.deps.open = (id: string, meta: Record<string, unknown>, msg: string) => {
    if (n++ === 0) throw new Error("boom");
    f.opened.push({ id, meta, msg });
    return Promise.resolve({ ok: true });
  };
  const stats = await runMedicineTasks([row("a", 2), row("b", 2, { responsible_user: "mom" })], f.deps);
  assertEquals(stats.task_failed, 1);
  assertEquals(stats.task_opened, 1);
});
