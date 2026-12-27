import {
  assertEquals,
  assertArrayIncludes,
} from "jsr:@std/assert@1";
import {
  prayerNotices,
  type Level,
  type Prayer,
  type Notice,
} from "./prayerLevel.ts";

function makePrayer(name: Prayer["name"], iso: string): Prayer {
  return { name, at: iso };
}

// Helper to format ISO without milliseconds for readability in tests
function iso(s: string): string {
  return new Date(s).toISOString();
}

Deno.test("disabled (null) returns empty", () => {
  const res = prayerNotices(null, "light", [], false);
  assertEquals(res, []);
});

Deno.test("disabled (false) returns empty", () => {
  const res = prayerNotices(false, "full", [], false);
  assertEquals(res, []);
});

Deno.test("light level produces one notice per prayer, no sound", () => {
  const prayers: Prayer[] = [
    makePrayer("fajr", "2026-12-16T04:00:00Z"),
    makePrayer("dhuhr", "2026-12-16T12:00:00Z"),
  ];
  const res = prayerNotices(true, "light", prayers, false);
  assertEquals(res.length, 2);
  for (const n of res) {
    assertEquals(n.sound, false);
    assertEquals(n.title.startsWith("حان وقت صلاة "), true);
  }
  assertEquals(res[0].at, iso("2026-12-16T04:00:00Z"));
  assertEquals(res[1].at, iso("2026-12-16T12:00:00Z"));
});

Deno.test("full level produces two notices per prayer, sound on main", () => {
  const prayers: Prayer[] = [
    makePrayer("asr", "2026-12-16T15:30:00Z"),
  ];
  const res = prayerNotices(true, "full", prayers, false);
  assertEquals(res.length, 2);

  const before = res[0];
  const main = res[1];

  assertEquals(before.title, "صلاة العصر بعد ١٠ دقايق");
  assertEquals(before.sound, false);
  assertEquals(before.at, iso("2026-12-16T15:20:00Z"));

  assertEquals(main.title, "حان وقت صلاة العصر");
  assertEquals(main.sound, true);
  assertEquals(main.at, iso("2026-12-16T15:30:00Z"));
});

Deno.test("null level defaults to light", () => {
  const prayers: Prayer[] = [
    makePrayer("maghrib", "2026-12-16T18:45:00Z"),
  ];
  const res = prayerNotices(true, null, prayers, false);
  assertEquals(res.length, 1);
  assertEquals(res[0].title, "حان وقت صلاة المغرب");
});

Deno.test("quietFajr suppresses sound even in full mode", () => {
  const prayers: Prayer[] = [
    makePrayer("fajr", "2026-12-16T04:00:00Z"),
  ];
  const res = prayerNotices(true, "full", prayers, true);
  // two notices: before (no sound) and main (sound false because quietFajr)
  assertEquals(res.length, 2);
  const main = res.find((n) => n.title.startsWith("حان وقت صلاة"));
  assertEquals(main?.sound, false);
});

Deno.test("invalid dates are skipped", () => {
  const prayers: Prayer[] = [
    makePrayer("isha", "invalid-date"),
    makePrayer("dhuhr", "2026-12-16T12:00:00Z"),
  ];
  const res = prayerNotices(true, "light", prayers, false);
  assertEquals(res.length, 1);
  assertEquals(res[0].title, "حان وقت صلاة الظهر");
});

Deno.test("output is sorted chronologically", () => {
  const prayers: Prayer[] = [
    makePrayer("dhuhr", "2026-12-16T12:00:00Z"),
    makePrayer("fajr", "2026-12-16T04:00:00Z"),
  ];
  const res = prayerNotices(true, "full", prayers, false);
  // Expected order: fajr before (10 min), fajr main, dhuhr before, dhuhr main
  const expectedTitles = [
    "صلاة الفجر بعد ١٠ دقايق",
    "حان وقت صلاة الفجر",
    "صلاة الظهر بعد ١٠ دقايق",
    "حان وقت صلاة الظهر",
  ];
  assertEquals(res.map((n) => n.title), expectedTitles);
});
