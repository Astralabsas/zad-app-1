import { assertEquals } from "jsr:@std/assert@1";
import { tripClash, type Trip, type LifeEvent } from "./tripClash.ts";

Deno.test("no clash", () => {
  const trip: Trip = { from: "2024-12-15", to: "2024-12-20", city: "دبي" };
  const events: LifeEvent[] = [
    { date: "2024-12-10", title: "امتحان رياضيات", person: "أحمد", kind: "exam" },
    { date: "2024-12-25", title: "دكتور أسنان", person: "مريم", kind: "doctor" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes, []);
  assertEquals(result.question, "مسافر إلى دبي وحدك أو مع أحد؟");
});

Deno.test("one exam with person", () => {
  const trip: Trip = { from: "2024-12-15", to: "2024-12-20", city: "الرياض" };
  const events: LifeEvent[] = [
    { date: "2024-12-17", title: "امتحان فيزياء", person: "سارة", kind: "exam" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة الرياض من ١٥/١٢ لـ٢٠/١٢ فيها امتحان سارة. كيف نرتّبها؟"
  );
});

Deno.test("person null wording", () => {
  const trip: Trip = { from: "2024-12-15", to: "2024-12-20", city: "جدة" };
  const events: LifeEvent[] = [
    { date: "2024-12-16", title: "موعد طبيب", person: null, kind: "doctor" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة جدة من ١٥/١٢ لـ٢٠/١٢ فيها موعد طبيب. كيف نرتّبها؟"
  );
});

Deno.test("several with count and sort order", () => {
  const trip: Trip = { from: "2024-12-10", to: "2024-12-20", city: "القاهرة" };
  const events: LifeEvent[] = [
    { date: "2024-12-15", title: "تجديد الضغط", person: "الأب", kind: "refill" },
    { date: "2024-12-12", title: "دكتور عيون", person: null, kind: "doctor" },
    { date: "2024-12-12", title: "امتحان كيمياء", person: "علي", kind: "exam" },
    { date: "2024-12-15", title: "امتحان أحياء", person: "منى", kind: "exam" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 4);

  // Sorting checks:
  // Dec 12: exam (علي) then doctor (null)
  // Dec 15: exam (منى) then refill (الأب)
  assertEquals(result.clashes[0].title, "امتحان كيمياء");
  assertEquals(result.clashes[1].title, "دكتور عيون");
  assertEquals(result.clashes[2].title, "امتحان أحياء");
  assertEquals(result.clashes[3].title, "تجديد الضغط");

  assertEquals(
    result.question,
    "رحلة القاهرة من ١٠/١٢ لـ٢٠/١٢ فيها امتحان علي و٣ أمور أخرى. كيف نرتّبها؟"
  );
});

Deno.test("other ignored", () => {
  const trip: Trip = { from: "2024-12-15", to: "2024-12-20", city: "عمان" };
  const events: LifeEvent[] = [
    { date: "2024-12-17", title: "حفلة تخرج", person: "عمر", kind: "other" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes, []);
  assertEquals(result.question, "مسافر إلى عمان وحدك أو مع أحد؟");
});

Deno.test("edges inclusive", () => {
  const trip: Trip = { from: "2024-12-15", to: "2024-12-20", city: "الدمام" };
  const events: LifeEvent[] = [
    { date: "2024-12-15T09:00:00Z", title: "امتحان تاريخ", person: "خالد", kind: "exam" },
    { date: "2024-12-20T18:00:00Z", title: "تجديد دواء السكر", person: "الأم", kind: "refill" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 2);
  assertEquals(
    result.question,
    "رحلة الدمام من ١٥/١٢ لـ٢٠/١٢ فيها امتحان خالد و١ أمور أخرى. كيف نرتّبها؟"
  );
});

Deno.test("swapped dates", () => {
  const trip: Trip = { from: "2024-12-20", to: "2024-12-15", city: "الإسكندرية" };
  const events: LifeEvent[] = [
    { date: "2024-12-18", title: "موعد طبيب أطفال", person: "يوسف", kind: "doctor" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة الإسكندرية من ١٥/١٢ لـ٢٠/١٢ فيها موعد طبيب يوسف. كيف نرتّبها؟"
  );
});

Deno.test("day/month digits without leading zeros", () => {
  const trip: Trip = { from: "2024-01-05", to: "2024-09-09", city: "أسوان" };
  const events: LifeEvent[] = [
    { date: "2024-05-03", title: "تجديد دواء", person: null, kind: "refill" },
  ];

  const result = tripClash(trip, events);
  assertEquals(result.clashes.length, 1);
  assertEquals(
    result.question,
    "رحلة أسوان من ٥/١ لـ٩/٩ فيها تجديد دواء. كيف نرتّبها؟"
  );
});
