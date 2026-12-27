import { assertEquals } from "jsr:@std/assert@1";
import { tripClash, Trip, LifeEvent } from "./tripClash.ts";

Deno.test("no clash", () => {
  const trip: Trip = { from: "2024-10-01", to: "2024-10-05", city: "القاهرة" };
  const events: LifeEvent[] = [
    { date: "2024-10-10", title: "Dentist", person: "أحمد", kind: "doctor" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes, []);
  assertEquals(result.question, "رايح القاهرة لوحدك ولا مع حد؟");
});

Deno.test("one exam with person", () => {
  const trip: Trip = { from: "2024-10-01", to: "2024-10-05", city: "الإسكندرية" };
  const events: LifeEvent[] = [
    { date: "2024-10-03", title: "Math Exam", person: "سارة", kind: "exam" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة الإسكندرية من ١/١٠ لـ٥/١٠ فيها امتحان سارة. نرتّب إزاي؟"
  );
});

Deno.test("person null wording", () => {
  const trip: Trip = { from: "2024-11-10", to: "2024-11-15", city: "أسوان" };
  const events: LifeEvent[] = [
    { date: "2024-11-12", title: "Checkup", person: null, kind: "doctor" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة أسوان من ١٠/١١ لـ١٥/١١ فيها ميعاد دكتور. نرتّب إزاي؟"
  );
});

Deno.test("several with count and sort order", () => {
  const trip: Trip = { from: "2024-12-01", to: "2024-12-10", city: "جدة" };
  const events: LifeEvent[] = [
    { date: "2024-12-05", title: "Insulin", person: "أبي", kind: "refill" },
    { date: "2024-12-02", title: "Checkup", person: "أمي", kind: "doctor" },
    { date: "2024-12-02", title: "Physics", person: "علي", kind: "exam" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 3);
  assertEquals(result.clashes[0].title, "Physics");
  assertEquals(result.clashes[1].title, "Checkup");
  assertEquals(result.clashes[2].title, "Insulin");
  assertEquals(
    result.question,
    "رحلة جدة من ١/١٢ لـ١٠/١٢ فيها امتحان علي و٢ حاجات تانية. نرتّب إزاي؟"
  );
});

Deno.test("'other' ignored", () => {
  const trip: Trip = { from: "2024-06-01", to: "2024-06-05", city: "دبي" };
  const events: LifeEvent[] = [
    { date: "2024-06-03", title: "Birthday party", person: "خالد", kind: "other" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes, []);
  assertEquals(result.question, "رايح دبي لوحدك ولا مع حد؟");
});

Deno.test("edges inclusive", () => {
  const trip: Trip = { from: "2024-07-10", to: "2024-07-20", city: "شرم الشيخ" };
  const events: LifeEvent[] = [
    { date: "2024-07-10", title: "BP Meds", person: null, kind: "refill" },
    { date: "2024-07-20", title: "Final Exam", person: "عمر", kind: "exam" },
    { date: "2024-07-09", title: "Early Event", person: null, kind: "exam" },
    { date: "2024-07-21", title: "Late Event", person: null, kind: "exam" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 2);
  assertEquals(result.clashes[0].date, "2024-07-10");
  assertEquals(result.clashes[1].date, "2024-07-20");
  assertEquals(
    result.question,
    "رحلة شرم الشيخ من ١٠/٧ لـ٢٠/٧ فيها تجديد دوا و١ حاجات تانية. نرتّب إزاي؟"
  );
});

Deno.test("swapped dates", () => {
  const trip: Trip = { from: "2024-08-25", to: "2024-08-15", city: "الرياض" };
  const events: LifeEvent[] = [
    { date: "2024-08-18", title: "Doctor Visit", person: "فاطمة", kind: "doctor" },
  ];
  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة الرياض من ١٥/٨ لـ٢٥/٨ فيها ميعاد دكتور فاطمة. نرتّب إزاي؟"
  );
});

Deno.test("day/month digits without leading zeros", () => {
  const trip: Trip = { from: "2024-01-09", to: "2024-09-01", city: "الغردقة" };
  const events: LifeEvent[] = [
    { date: "2024-01-09", title: "Skin check", person: "مريم", kind: "doctor" },
  ];
  const result = tripClash(trip, events);
  assertEquals(
    result.question,
    "رحلة الغردقة من ٩/١ لـ١/٩ فيها ميعاد دكتور مريم. نرتّب إزاي؟"
  );
});
