import { assertEquals } from "jsr:@std/assert@1";
import { occasionPlan, type Holder, type Occasion } from "./occasionPlan.ts";

Deno.test("eid titles and order", () => {
  const tasks = occasionPlan("eid", []);
  assertEquals(
    tasks.map((t) => t.title),
    ["لبس العيد", "حلويات وكحك", "العيدية"],
  );
  assertEquals(
    tasks.map((t) => t.daysBefore),
    [10, 3, 2],
  );
});

Deno.test("ramadan titles and order", () => {
  const tasks = occasionPlan("ramadan", []);
  assertEquals(
    tasks.map((t) => t.title),
    ["تموين رمضان", "ميزانية الشهر"],
  );
  assertEquals(
    tasks.map((t) => t.daysBefore),
    [7, 5],
  );
});

Deno.test("birthday titles and order", () => {
  const tasks = occasionPlan("birthday", []);
  assertEquals(
    tasks.map((t) => t.title),
    ["الهدية", "التورتة"],
  );
  assertEquals(
    tasks.map((t) => t.daysBefore),
    [5, 1],
  );
});

Deno.test("school_start titles and order", () => {
  const tasks = occasionPlan("school_start", []);
  assertEquals(
    tasks.map((t) => t.title),
    ["الأدوات والكتب", "مصاريف المدرسة", "مواعيد المواصلات"],
  );
  assertEquals(
    tasks.map((t) => t.daysBefore),
    [14, 10, 7],
  );
});

Deno.test("owner picked by domain", () => {
  const holders: Holder[] = [
    { userId: "u1", domains: ["shopping"], minor: false },
    { userId: "u2", domains: ["money"], minor: false },
  ];
  const tasks = occasionPlan("eid", holders);
  assertEquals(tasks[0].ownerId, "u1");
  assertEquals(tasks[0].why, "ماسك المشتريات");
  assertEquals(tasks[1].ownerId, "u1");
  assertEquals(tasks[1].why, "ماسك المشتريات");
  assertEquals(tasks[2].ownerId, "u2");
  assertEquals(tasks[2].why, "ماسك الفلوس");
});

Deno.test("minor skipped", () => {
  const holders: Holder[] = [
    { userId: "m1", domains: ["shopping"], minor: true },
    { userId: "u1", domains: ["shopping"], minor: false },
  ];
  const tasks = occasionPlan("birthday", holders);
  assertEquals(tasks[0].ownerId, "u1");
  assertEquals(tasks[1].ownerId, "u1");
});

Deno.test("no holder -> null + why", () => {
  const tasks = occasionPlan("eid", []);
  for (const t of tasks) {
    assertEquals(t.ownerId, null);
    assertEquals(t.why, "محتاج حد يمسكه");
  }
});

Deno.test("first match wins", () => {
  const holders: Holder[] = [
    { userId: "u1", domains: ["shopping"], minor: false },
    { userId: "u2", domains: ["shopping"], minor: false },
  ];
  const tasks = occasionPlan("birthday", holders);
  assertEquals(tasks[0].ownerId, "u1");
  assertEquals(tasks[1].ownerId, "u1");
});

Deno.test("schedule domain owner", () => {
  const holders: Holder[] = [
    { userId: "u1", domains: ["schedule"], minor: false },
  ];
  const tasks = occasionPlan("school_start", holders);
  assertEquals(tasks[2].ownerId, "u1");
  assertEquals(tasks[2].why, "ماسك المواعيد");
  assertEquals(tasks[0].ownerId, null);
  assertEquals(tasks[1].ownerId, null);
});
