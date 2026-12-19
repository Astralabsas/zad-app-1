import { assertEquals } from "jsr:@std/assert@1";
import {
  DAILY_NOTIFICATION_PUSH_CAP,
  decideNotificationPush, HELD_PUSH_REASONS, isPlanWelcome, isSafetyNotice, PUSH_GAP_MS,
  notificationText,
  type PushContext,
  validNotificationId,
} from "./notificationPush.ts";

// 12:00 UTC = 14:00 Cairo (UTC+2 in winter): awake. 22:00 UTC = 00:00 Cairo: asleep (default window).
const NOON = Date.UTC(2026, 10, 22, 12, 0, 0);
const NIGHT = Date.UTC(2026, 10, 22, 22, 0, 0);
const base: PushContext = {
  alreadyClaimed: false, tz: "Africa/Cairo", sleepBed: null, sleepWake: null, sentLast24h: 0,
};

Deno.test("awake, fresh, under the cap: send", () => {
  assertEquals(decideNotificationPush(base, NOON), { send: true });
});
Deno.test("same notification twice: duplicate wins over everything", () => {
  assertEquals(decideNotificationPush({ ...base, alreadyClaimed: true }, NIGHT), { send: false, reason: "duplicate" });
});
Deno.test("sleep window blocks (default), and a custom window moves it", () => {
  assertEquals(decideNotificationPush(base, NIGHT), { send: false, reason: "quiet_hours" });
  const lateOwl = { ...base, sleepBed: "02:00:00", sleepWake: "10:00:00" };
  assertEquals(decideNotificationPush(lateOwl, NIGHT), { send: true });
});
Deno.test("daily cap blocks at the cap, not below", () => {
  assertEquals(decideNotificationPush({ ...base, sentLast24h: DAILY_NOTIFICATION_PUSH_CAP - 1 }, NOON), { send: true });
  assertEquals(decideNotificationPush({ ...base, sentLast24h: DAILY_NOTIFICATION_PUSH_CAP }, NOON), { send: false, reason: "daily_cap" });
});
Deno.test("text is the notification itself, nothing added", () => {
  assertEquals(notificationText(" 🛒 ناقصك حاجة ", " لبن عند محل X "), "🛒 ناقصك حاجة\n\nلبن عند محل X");
  assertEquals(notificationText("", "نص بس"), "نص بس");
});
Deno.test("notification id must be a uuid", () => {
  assertEquals(validNotificationId("3f2b8c1e-8a46-4a8e-9a53-0d6c1a2b3c4d"), true);
  assertEquals(validNotificationId("x"), false);
  assertEquals(validNotificationId(5), false);
});
Deno.test("a paid plan's welcome answers the payment: not held for the night or the cap, and still sent once", () => {
  for (const t of ["أهلاً بيك في الباقة الأساسية", "Welcome to Zad Basic", "Zad Basic paketine hoş geldin"]) {
    assertEquals(isPlanWelcome(t), true, t);
    assertEquals(decideNotificationPush({ ...base, sentLast24h: 99 }, NIGHT, t), { send: true }, t);
    assertEquals(decideNotificationPush({ ...base, alreadyClaimed: true }, NOON, t), { send: false, reason: "duplicate" }, t);
  }
  assertEquals(isPlanWelcome("تنبيه الميزانية"), false);
});

// 2026-12 production: the bot pushed notifications with no look at what other paths had just sent.
Deno.test("a notification right after another message waits (held, not dropped); later it goes", () => {
  const recent = { ...base, lastOutboundMs: NOON - 60_000 };
  assertEquals(decideNotificationPush(recent, NOON, "🛒 ناقصك حاجة"), { send: false, reason: "too_soon" });
  assertEquals(decideNotificationPush({ ...base, lastOutboundMs: NOON - PUSH_GAP_MS - 1 }, NOON, "x"), { send: true });
  assertEquals(HELD_PUSH_REASONS.includes("too_soon") && HELD_PUSH_REASONS.includes("quiet_hours"), true);
});

Deno.test("plan welcome and safety notices are never delayed, in quiet hours or right after another message", () => {
  const recent = { ...base, lastOutboundMs: NIGHT - 1000 };
  assertEquals(decideNotificationPush(recent, NIGHT, "أهلاً بيك في الباقة الأساسية"), { send: true });
  for (const t of ["حان موعد جرعة الدواء", "نداء طوارئ من غير رد", "ابنك خرج من المدرسة", "فيه جرعة فائتة"]) {
    assertEquals(decideNotificationPush(recent, NIGHT, t), { send: true }, t);
    assertEquals(isSafetyNotice(t), true, t);
  }
  for (const t of ["🛒 ناقصك حاجة", "الدوا قرب يخلص", "ابنك كمّل هدفه"]) assertEquals(isSafetyNotice(t), false, t);
});

Deno.test("quiet hours use the person's own zone: 12:00 UTC is 07:00 in New York, still asleep until 07 only if window says so", () => {
  const ny = { ...base, tz: "America/New_York" };
  // 06:00 New York = 11:00 UTC: asleep there, though 13:00 in Cairo.
  const sixNy = Date.UTC(2026, 11, 3, 11, 0, 0);
  assertEquals(decideNotificationPush(ny, sixNy, "x"), { send: false, reason: "quiet_hours" });
  assertEquals(decideNotificationPush(base, sixNy, "x"), { send: true });
});
