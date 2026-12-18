import { assertEquals } from "jsr:@std/assert@1";
import { nearPlace, type Med, type Need, type PlaceKind } from "./nearPlace.ts";

Deno.test("recent nudge blocks", () => {
  const now = "2024-01-15T12:00:00Z";
  const lastNudgeAt = "2024-01-15T10:00:00Z"; // 2 hours ago
  const meds: Med[] = [{ name: "Aspirin", owner: null, daysLeft: 2 }];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, lastNudgeAt, now);
  assertEquals(result, null);
});

Deno.test("pharmacy one med with owner", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [{ name: "Aspirin", owner: "Grandpa", daysLeft: 2 }];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, null, now);
  assertEquals(result, "إنت جنب الصيدلية، ودوا Grandpa (Aspirin) فاضله ٢ يوم.");
});

Deno.test("pharmacy one med without owner", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [{ name: "Ibuprofen", owner: null, daysLeft: 3 }];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, null, now);
  assertEquals(result, "إنت جنب الصيدلية، وIbuprofen فاضله ٣ يوم.");
});

Deno.test("daysLeft 0 wording", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [{ name: "Paracetamol", owner: null, daysLeft: 0 }];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, null, now);
  assertEquals(result, "إنت جنب الصيدلية، وParacetamol خلص النهارده.");
});

Deno.test("several meds with count", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [
    { name: "MedB", owner: null, daysLeft: 2 },
    { name: "MedA", owner: null, daysLeft: 1 },
    { name: "MedC", owner: null, daysLeft: 3 },
  ];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, null, now);
  // Sorted: MedA (1), MedB (2), MedC (3). First is MedA.
  assertEquals(result, "إنت جنب الصيدلية، وMedA فاضله ١ يوم. و٢ أدوية تانية قربت تخلص.");
});

Deno.test("meds above 3 days ignored", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [
    { name: "MedX", owner: null, daysLeft: 5 },
    { name: "MedY", owner: null, daysLeft: 10 },
  ];
  const needs: Need[] = [];
  const result = nearPlace("pharmacy", meds, needs, null, now);
  assertEquals(result, null);
});

Deno.test("supermarket with >3 items", () => {
  const now = "2024-01-15T12:00:00Z";
  const needs: Need[] = [
    { item: "Milk" },
    { item: "Bread" },
    { item: "Eggs" },
    { item: "Cheese" },
    { item: "Butter" },
  ];
  const meds: Med[] = [];
  const result = nearPlace("supermarket", meds, needs, null, now);
  assertEquals(result, "إنت جنب السوبرماركت، ومحتاجين: Milk، Bread، Eggs و٢ كمان.");
});

Deno.test("home, work, and school return null", () => {
  const now = "2024-01-15T12:00:00Z";
  const meds: Med[] = [{ name: "Aspirin", owner: null, daysLeft: 2 }];
  const needs: Need[] = [{ item: "Milk" }];
  for (const kind of ["home", "work", "school"] as PlaceKind[]) {
    assertEquals(nearPlace(kind, meds, needs, null, now), null);
  }
});

Deno.test("Arabic-Indic digits", () => {
  const now = "2024-01-15T12:00:00Z";
  const validMeds: Med[] = [{ name: "Med", owner: null, daysLeft: 3 }];
  const result = nearPlace("pharmacy", validMeds, [], null, now);
  if (result !== null) {
    assertEquals(result.includes("٣"), true);
    assertEquals(result.includes("3"), false);
  }
});

Deno.test("cooldown boundary at 6h and invalid/empty input defense", () => {
  const now = "2024-01-15T12:00:00Z";
  const sixHoursAgo = "2024-01-15T06:00:00Z";
  const meds: Med[] = [
    { name: "   ", owner: null, daysLeft: 1 },
    { name: "Insulin", owner: null, daysLeft: NaN },
    { name: "Panadol", owner: null, daysLeft: -1 },
  ];
  // At exactly 6 hours, cooldown has elapsed.
  assertEquals(
    nearPlace("pharmacy", meds, [], sixHoursAgo, now),
    "إنت جنب الصيدلية، وPanadol خلص النهارده.",
  );
  // Empty supermarket needs returns null.
  assertEquals(nearPlace("supermarket", [], [{ item: "  " }], null, now), null);
});
