import { assertEquals } from "jsr:@std/assert@1";
import { type Prayer, prayerNotices } from "./prayerLevel.ts";

const samplePrayers: Prayer[] = [
  { name: "fajr", at: "2025-05-01T04:30:00.000Z" },
  { name: "dhuhr", at: "2025-05-01T12:00:00.000Z" },
  { name: "asr", at: "2025-05-01T15:30:00.000Z" },
  { name: "maghrib", at: "2025-05-01T18:15:00.000Z" },
  { name: "isha", at: "2025-05-01T19:45:00.000Z" },
];

Deno.test("null enabled returns empty array", () => {
  const notices = prayerNotices(null, "full", samplePrayers, false);
  assertEquals(notices, []);
});

Deno.test("false enabled returns empty array", () => {
  const notices = prayerNotices(false, "light", samplePrayers, false);
  assertEquals(notices, []);
});

Deno.test("light level creates one silent notice per prayer at prayer time", () => {
  const notices = prayerNotices(true, "light", samplePrayers, false);
  assertEquals(notices.length, 5);
  assertEquals(notices[0], {
    at: "2025-05-01T04:30:00.000Z",
    title: "حان وقت صلاة الفجر",
    sound: false,
  });
  assertEquals(notices[1], {
    at: "2025-05-01T12:00:00.000Z",
    title: "حان وقت صلاة الظهر",
    sound: false,
  });
  assertEquals(notices.every((n) => n.sound === false), true);
});

Deno.test("null level defaults to light", () => {
  const noticesExplicit = prayerNotices(true, "light", samplePrayers, false);
  const noticesDefault = prayerNotices(true, null, samplePrayers, false);
  assertEquals(noticesDefault, noticesExplicit);
});

Deno.test("full level creates reminder 10 minutes before and notice at time with sound", () => {
  const prayers: Prayer[] = [{ name: "dhuhr", at: "2025-05-01T12:00:00.000Z" }];
  const notices = prayerNotices(true, "full", prayers, false);
  assertEquals(notices.length, 2);
  assertEquals(notices[0], {
    at: "2025-05-01T11:50:00.000Z",
    title: "صلاة الظهر بعد ١٠ دقايق",
    sound: false,
  });
  assertEquals(notices[1], {
    at: "2025-05-01T12:00:00.000Z",
    title: "حان وقت صلاة الظهر",
    sound: true,
  });
});

Deno.test("quietFajr silences fajr notice in full mode while leaving others audible", () => {
  const prayers: Prayer[] = [
    { name: "fajr", at: "2025-05-01T04:30:00.000Z" },
    { name: "asr", at: "2025-05-01T15:30:00.000Z" },
  ];
  const quietNotices = prayerNotices(true, "full", prayers, true);
  const fajrNotices = quietNotices.filter((n) => n.title.includes("الفجر"));
  const asrNotices = quietNotices.filter((n) => n.title.includes("العصر"));

  assertEquals(fajrNotices.every((n) => n.sound === false), true);
  assertEquals(asrNotices.find((n) => n.title === "حان وقت صلاة العصر")?.sound, true);

  const loudNotices = prayerNotices(true, "full", prayers, false);
  assertEquals(loudNotices.find((n) => n.title === "حان وقت صلاة الفجر")?.sound, true);
});

Deno.test("invalid date is skipped", () => {
  const prayers: Prayer[] = [
    { name: "fajr", at: "not-a-valid-date" },
    { name: "dhuhr", at: "2025-05-01T12:00:00.000Z" },
  ];
  const notices = prayerNotices(true, "light", prayers, false);
  assertEquals(notices.length, 1);
  assertEquals(notices[0].title, "حان وقت صلاة الظهر");
});

Deno.test("output is sorted ascending by at", () => {
  const unsortedPrayers: Prayer[] = [
    { name: "isha", at: "2025-05-01T19:45:00.000Z" },
    { name: "fajr", at: "2025-05-01T04:30:00.000Z" },
    { name: "dhuhr", at: "2025-05-01T12:00:00.000Z" },
  ];
  const notices = prayerNotices(true, "full", unsortedPrayers, false);
  const timestamps = notices.map((n) => Date.parse(n.at));
  for (let i = 1; i < timestamps.length; i++) {
    assertEquals(timestamps[i] >= timestamps[i - 1], true);
  }
});
