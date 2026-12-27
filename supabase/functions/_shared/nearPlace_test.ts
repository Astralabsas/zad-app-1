import { assertEquals } from "jsr:@std/assert@1";
import { Med, Need, nearPlace } from "./nearPlace.ts";

const now = "2025-05-10T12:00:00Z";

Deno.test("recent nudge blocks (within 6 hours)", () => {
  const lastNudgeAt = "2025-05-10T08:00:00Z"; // 4 hours ago
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 2 }];
  const result = nearPlace("pharmacy", meds, [], lastNudgeAt, now);
  assertEquals(result, null);
});

Deno.test("older nudge allows nudge (more than 6 hours)", () => {
  const lastNudgeAt = "2025-05-10T05:00:00Z"; // 7 hours ago
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 2 }];
  const result = nearPlace("pharmacy", meds, [], lastNudgeAt, now);
  assertEquals(result, "إنت جنب الصيدلية، ودوا جدو (بنادول) فاضله ٢ يوم.");
});

Deno.test("pharmacy one med with owner", () => {
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 2 }];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(result, "إنت جنب الصيدلية، ودوا جدو (بنادول) فاضله ٢ يوم.");
});

Deno.test("pharmacy one med without owner", () => {
  const meds: Med[] = [{ name: "أسبرين", owner: null, daysLeft: 1 }];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(result, "إنت جنب الصيدلية، وأسبرين فاضله ١ يوم.");
});

Deno.test("pharmacy daysLeft 0 wording", () => {
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 0 }];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(result, "إنت جنب الصيدلية، ودوا جدو (بنادول) خلص النهارده.");
});

Deno.test("pharmacy several meds with count and sorting", () => {
  const meds: Med[] = [
    { name: "فيتامين", owner: null, daysLeft: 3 },
    { name: "بنادول", owner: "جدو", daysLeft: 1 },
    { name: "أوميقا", owner: "ماما", daysLeft: 1 },
  ];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(
    result,
    "إنت جنب الصيدلية، ودوا ماما (أوميقا) فاضله ١ يوم و٢ أدوية تانية قربت تخلص."
  );
});

Deno.test("meds above 3 days ignored", () => {
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 4 }];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(result, null);
});

Deno.test("supermarket with >3 items", () => {
  const needs: Need[] = [
    { item: "لبن" },
    { item: "بيض" },
    { item: "جبنة" },
    { item: "عيش" },
    { item: "زيت" },
  ];
  const result = nearPlace("supermarket", [], needs, null, now);
  assertEquals(result, "إنت جنب السوبرماركت، ومحتاجين: لبن، بيض، جبنة و٢ كمان.");
});

Deno.test("supermarket with <=3 items and empty needs", () => {
  const needs: Need[] = [{ item: "لبن" }, { item: "بيض" }];
  const result1 = nearPlace("supermarket", [], needs, null, now);
  assertEquals(result1, "إنت جنب السوبرماركت، ومحتاجين: لبن، بيض.");

  const result2 = nearPlace("supermarket", [], [], null, now);
  assertEquals(result2, null);
});

Deno.test("home returns null", () => {
  const meds: Med[] = [{ name: "بنادول", owner: "جدو", daysLeft: 1 }];
  const needs: Need[] = [{ item: "لبن" }];
  assertEquals(nearPlace("home", meds, needs, null, now), null);
  assertEquals(nearPlace("work", meds, needs, null, now), null);
  assertEquals(nearPlace("school", meds, needs, null, now), null);
});

Deno.test("Arabic-Indic digits conversion", () => {
  const meds: Med[] = [{ name: "دوا", owner: null, daysLeft: 3 }];
  const result = nearPlace("pharmacy", meds, [], null, now);
  assertEquals(result?.includes("٣"), true);
});
