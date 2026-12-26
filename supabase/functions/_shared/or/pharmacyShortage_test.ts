import { assert, assertEquals } from "jsr:@std/assert@1";
import { DEFAULT_QUIET } from "../../zad-brain/shared.ts";
import {
  type PharmacyItemRow,
  pickNearestPharmacies,
  planPharmacyShortage,
  shortageDedupeKey,
  shortageMessage,
  toStockInput,
} from "./pharmacyShortage.ts";

const item = (id: string, name: string, rem: number | null, per: number | null, units: number | null = 1): PharmacyItemRow => ({
  id, name, remaining_quantity: rem, daily_dose_count: per, units_per_dose: units,
});
const base = { localHour: 12, quiet: DEFAULT_QUIET, sentTodayCount: 0 };

Deno.test("no medicines -> none", () => {
  assertEquals(planPharmacyShortage({ ...base, items: [] }).decision, "none");
});

Deno.test("plenty of stock, no schedule, no balance -> none", () => {
  const p = planPharmacyShortage({ ...base, items: [item("a", "x", 90, 1), item("b", "y", 1, 0), item("c", "z", null, 1)] });
  assertEquals(p.decision, "none");
});

Deno.test("short medicines are sent, nearest first, capped at 3 in the note", () => {
  const p = planPharmacyShortage({
    ...base,
    items: [item("a", "ا", 8, 2), item("b", "ب", 2, 2), item("c", "ج", 6, 2), item("d", "د", 4, 2), item("e", "ه", 100, 1)],
  });
  assertEquals(p.decision, "send");
  assertEquals(p.meds.map((m) => m.id), ["b", "d", "c"]);
  assertEquals(p.meds[0].days, 1);
});

Deno.test("units per dose counts", () => {
  assertEquals(toStockInput(item("a", "x", 10, 2, 2))?.unitsPerDose, 2);
  assertEquals(planPharmacyShortage({ ...base, items: [item("a", "x", 10, 2, 2)] }).meds[0].days, 2.5);
  assertEquals(toStockInput(item("a", "x", 10, 2, null))?.unitsPerDose, 1);
});

Deno.test("daily cap -> capped", () => {
  assertEquals(planPharmacyShortage({ ...base, sentTodayCount: 1, items: [item("a", "x", 2, 2)] }).decision, "capped");
  assertEquals(planPharmacyShortage({ ...base, sentTodayCount: 1, cap: 2, items: [item("a", "x", 2, 2)] }).decision, "send");
});

Deno.test("quiet hours -> quiet, but nothing short stays none", () => {
  assertEquals(planPharmacyShortage({ ...base, localHour: 2, items: [item("a", "x", 2, 2)] }).decision, "quiet");
  assertEquals(planPharmacyShortage({ ...base, localHour: 2, items: [] }).decision, "none");
});

Deno.test("owner's items only: the plan has ids and names, never a person (privacy lives in the RPC)", () => {
  const p = planPharmacyShortage({ ...base, items: [{ ...item("a", "x", 2, 2), for_person: "ماما", is_private: true } as PharmacyItemRow] });
  assert(!JSON.stringify(p).includes("ماما"));
});

const places = [
  { name: "بعيدة", lat: 30.06, lon: 31.25 },
  { name: "قريبة", lat: 30.0451, lon: 31.2391 },
  { name: "وسط", lat: 30.05, lon: 31.24 },
  { name: " ", lat: 30, lon: 31 },
];

Deno.test("pickNearestPharmacies orders by distance and returns metres", () => {
  const r = pickNearestPharmacies(places, 30.045, 31.239, 2);
  assertEquals(r.map((p) => p.name), ["قريبة", "وسط"]);
  assert(r[0].meters < 20 && r[1].meters > 400 && r[1].meters < 700, JSON.stringify(r));
  assertEquals(pickNearestPharmacies([], 30, 31), []);
  assertEquals(pickNearestPharmacies(places, 30.045, 31.239, 1).length, 1);
});

Deno.test("message: with and without a pharmacy", () => {
  const meds = [{ id: "a", name: "بنادول", days: 2, daysKnown: true }];
  assertEquals(shortageMessage(meds, { name: "صيدلية النور", meters: 350 }), "بنادول هيخلص بعد 2 يوم. أقرب صيدلية: صيدلية النور على بعد 350 متر.");
  assertEquals(shortageMessage(meds, null), "بنادول هيخلص بعد 2 يوم.");
  assertEquals(shortageMessage([{ id: "a", name: "س", days: 0, daysKnown: true }], null), "س خلص على حسابي. لو جبت جديد قولّي العدد وأنا أظبطه.");
  assertEquals(shortageMessage([{ id: "a", name: "س", days: 1.2, daysKnown: true }], null), "س هيخلص بعد 2 يوم.");
  assertEquals(shortageMessage([{ id: "a", name: "س", days: 2, daysKnown: false }], null), "س قرب يخلص، ومش معروف بيكفي كام يوم.");
  assert(!/[\u{1F300}-\u{1FAFF}☀-➿]/u.test(shortageMessage(meds, null)));
});

Deno.test("dedupe key", () => {
  assertEquals(shortageDedupeKey("abc", Date.UTC(2026, 10, 30, 12)), "pharmacy_short:abc:2026-11-30");
});
