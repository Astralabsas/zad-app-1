import { assert, assertEquals, assertFalse } from "jsr:@std/assert@1";
import {
  AlarmSender,
  alarmData,
  buildAlarmMessage,
  NATIVE_ALARM_FLAG_OFF_REFUSAL,
  NATIVE_ALARM_TOOL,
  parseNativeAlarmInput,
  pushAppointmentRing,
  ringData,
  setNativeAlarm,
  setNativeTimer,
} from "./nativeAlarm.ts";
import { intentToolHints } from "./specialists.ts";

// deno-lint-ignore no-explicit-any
const fakeSb = (rows: { token: string }[] | null, error: unknown = null): any => ({
  from: (t: string) => {
    assertEquals(t, "zad_fcm_tokens");
    const q = { select: () => q, eq: () => q, gt: () => Promise.resolve({ data: rows, error }) };
    return q;
  },
});
const sender = (ok: boolean, sent: { token: string; data: Record<string, string> }[] = [], configured = true): AlarmSender => ({
  configured: () => configured,
  send: (token, data) => {
    sent.push({ token, data });
    return Promise.resolve(ok ? "ok" : "failed");
  },
});
const base = { hour: 6, minute: 30, label: "الفجر" };

Deno.test("v2-2 validation: hour, minute, label, days", () => {
  for (const bad of [{ ...base, hour: 24 }, { ...base, hour: -1 }, { ...base, hour: 1.5 }, { ...base, hour: "6" }, { ...base, minute: 60 }, { ...base, label: " " }, { hour: 1, minute: 1 }, { ...base, days: "mon" }, { ...base, days: [8] }, { ...base, days: ["funday"] }]) {
    assert("error" in parseNativeAlarmInput(bad), JSON.stringify(bad));
  }
  const ok = parseNativeAlarmInput({ ...base, days: ["الجمعة", 1, "sat", 1] });
  assertEquals("value" in ok && ok.value.days, [1, 5, 6]);
  assertEquals("value" in parseNativeAlarmInput(base) && (parseNativeAlarmInput(base) as { value: { days: number[] } }).value.days, []);
});

Deno.test("v2-2 flag off: refuses, never touches db or sender", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  const out = await setNativeAlarm(fakeSb([{ token: "t" }]), "u", base, sender(true, sent), false);
  assertEquals(out, NATIVE_ALARM_FLAG_OFF_REFUSAL);
  assertEquals(sent.length, 0);
});

Deno.test("v2-2 flag off by default: tool absent from CHAT_TOOLS, no intent hint", async () => {
  const prev = Deno.env.get("ZAD_NATIVE_ALARM");
  Deno.env.delete("ZAD_NATIVE_ALARM");
  try {
    const { CHAT_TOOLS } = await import("./chatTools.ts");
    assertFalse(CHAT_TOOLS.some((t) => t.name === "set_native_alarm"));
    assertFalse(intentToolHints("صحيني الساعة ٦").includes("set_native_alarm"));
    Deno.env.set("ZAD_NATIVE_ALARM", "1");
    assert(intentToolHints("صحيني الساعة ٦").includes("set_native_alarm"));
    assert(intentToolHints("تايمر ١٠ دقايق للفرن").includes("set_native_timer"));
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_NATIVE_ALARM");
    else Deno.env.set("ZAD_NATIVE_ALARM", prev);
  }
});

Deno.test("v2-2 tool def shape", () => {
  assertEquals(NATIVE_ALARM_TOOL.name, "set_native_alarm");
  assertEquals((NATIVE_ALARM_TOOL.input_schema as { required: string[] }).required, ["hour", "minute", "label"]);
});

Deno.test("v2-2 invalid args return refusal before any send", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  const out = await setNativeAlarm(fakeSb([{ token: "t" }]), "u", { ...base, hour: 99 }, sender(true, sent), true);
  assert(out.startsWith("مرفوض:"));
  assertEquals(sent.length, 0);
});

Deno.test("v2-2 no token -> fallback", async () => {
  const out = JSON.parse(await setNativeAlarm(fakeSb([]), "u", { ...base, days: [1] }, sender(true), true));
  assertEquals(out.status, "fallback_to_inapp_reminder");
  assertEquals(out.reason, "no_active_device");
  assertEquals([out.hour, out.minute, out.label, out.days], [6, 30, "الفجر", [1]]);
  assert(out.instruction.includes("تذكير"));
});

Deno.test("v2-2 fcm not configured -> fallback", async () => {
  const out = JSON.parse(await setNativeAlarm(fakeSb([{ token: "t" }]), "u", base, sender(true, [], false), true));
  assertEquals([out.status, out.reason], ["fallback_to_inapp_reminder", "fcm_not_configured"]);
});

Deno.test("v2-2 token lookup error -> fallback", async () => {
  const out = JSON.parse(await setNativeAlarm(fakeSb(null, { message: "x" }), "u", base, sender(true), true));
  assertEquals(out.reason, "token_lookup_failed");
});

Deno.test("v2-2 send fails for all tokens -> fallback", async () => {
  const out = JSON.parse(await setNativeAlarm(fakeSb([{ token: "a" }, { token: "b" }]), "u", base, sender(false), true));
  assertEquals([out.status, out.reason], ["fallback_to_inapp_reminder", "send_failed"]);
});

Deno.test("v2-2 success: sent status, one send per token, exact data keys", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  const out = JSON.parse(await setNativeAlarm(fakeSb([{ token: "a" }, { token: "b" }]), "u", { ...base, days: ["الخميس", 5] }, sender(true, sent), true));
  assertEquals([out.status, out.devices], ["sent", 2]);
  assertEquals(sent.map((s) => s.token), ["a", "b"]);
  assertEquals(Object.keys(sent[0].data).sort(), ["action", "days", "hour", "label", "minute"]);
  assertEquals(sent[0].data, { action: "SET_NATIVE_ALARM", hour: "6", minute: "30", label: "الفجر", days: "[4,5]" });
});

Deno.test("v2-2 FCM message is data-only with high priority", () => {
  const msg = buildAlarmMessage("tok", alarmData({ ...base, days: [] }));
  assertFalse("notification" in msg.message);
  assertEquals(msg.message.android.priority, "HIGH");
  assertEquals(msg.message.token, "tok");
  for (const v of Object.values(msg.message.data)) assertEquals(typeof v, "string");
});

Deno.test("8.4 timer: sends the payload the app parses, and never claims it started when it did not", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  const db = fakeSb([{ token: "a" }]);
  const out = JSON.parse(await setNativeTimer(db, "u", { duration_seconds: 600, label: "الفرن" }, sender(true, sent), true));
  assertEquals(out.status, "sent");
  assertEquals(sent[0].data, { action: "SET_NATIVE_TIMER", durationSeconds: "600", label: "الفرن" });
  assertEquals(JSON.parse(await setNativeTimer(db, "u", { duration_seconds: 600 }, sender(false), true)).status, "not_started");
  for (const bad of [0, -5, 1.5, 86_401, "600", undefined]) {
    assert((await setNativeTimer(db, "u", { duration_seconds: bad }, sender(true, sent), true)).startsWith("مرفوض:"), String(bad));
  }
  assert((await setNativeTimer(db, "u", { duration_seconds: 600 }, sender(true, sent), false)).startsWith("مرفوض:"));
  assertEquals(sent.length, 1);
});

const ring = { id: "ap1", title: "الدكتور", starts_at: "2026-12-20T17:00:00+02:00", remind_minutes_before: 30, recurrence: "weekly", for_person: "ماما" };

Deno.test("ring push: add and update carry the full row, delete carries id and cancelled", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  const db = fakeSb([{ token: "a" }]);
  await pushAppointmentRing(db, "u", ringData(ring, "Africa/Cairo", false), sender(true, sent), true);
  assertEquals(sent[0].data, {
    action: "APPOINTMENT_RING", id: "ap1", cancelled: "0", name: "الدكتور", starts_at: "2026-12-20T17:00:00+02:00",
    remind: "30", recurrence: "weekly", for_person: "ماما", time_zone: "Africa/Cairo",
  });
  await pushAppointmentRing(db, "u", ringData({ ...ring, title: "الدكتور 2" }, "Africa/Cairo", false), sender(true, sent), true);
  assertEquals(sent[1].data.name, "الدكتور 2");
  await pushAppointmentRing(db, "u", ringData({ id: "ap1" }, "UTC", true), sender(true, sent), true);
  assertEquals(sent[2].data, { action: "APPOINTMENT_RING", id: "ap1", cancelled: "1" });
});

Deno.test("ring push: flag off sends nothing, failure never throws", async () => {
  const sent: { token: string; data: Record<string, string> }[] = [];
  await pushAppointmentRing(fakeSb([{ token: "a" }]), "u", ringData(ring, "UTC", false), sender(true, sent), false);
  assertEquals(sent.length, 0);
  await pushAppointmentRing(fakeSb([{ token: "a" }]), "u", ringData(ring, "UTC", false), sender(false), true);
  await pushAppointmentRing(fakeSb(null, { message: "x" }), "u", ringData(ring, "UTC", false), sender(true), true);
  const throwing: AlarmSender = { configured: () => true, send: () => { throw new Error("boom"); } };
  await pushAppointmentRing(fakeSb([{ token: "a" }]), "u", ringData(ring, "UTC", false), throwing, true);
  // deno-lint-ignore no-explicit-any
  await pushAppointmentRing({ from: () => { throw new Error("db"); } } as any, "u", ringData(ring, "UTC", false), sender(true), true);
});

Deno.test("ring push: keys sent equal the keys the Flutter side reads", async () => {
  const dart = (await Promise.all([
    Deno.readTextFile(new URL("../../../zad_flutter/lib/shared/alerts/domain/appointment_ring.dart", import.meta.url)),
    Deno.readTextFile(new URL("../../../zad_flutter/lib/shared/alerts/data/appointment_rings.dart", import.meta.url)),
  ])).join("\n");
  const read = new Set([...dart.matchAll(/data\['(\w+)'\]/g)].map((m) => m[1]));
  assertEquals(Object.keys(ringData(ring, "UTC", false)).sort(), [...read].sort());
  assertEquals(ringData(ring, "UTC", false).action, dart.match(/kRingPushAction = '(\w+)'/)![1]);
});
