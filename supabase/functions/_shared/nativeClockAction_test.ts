import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  buildNativeClockDispatch,
  isoDayToCalendarDay,
  NATIVE_CLOCK_CHANNEL,
  NATIVE_CLOCK_FLAG,
  nativeClockEnabled,
  parseNaturalClockCommand,
  SET_NATIVE_ALARM_ACTION,
  SET_NATIVE_TIMER_ACTION,
  toFcmClockPayload,
  toMethodChannelCall,
  validateNativeAlarmAction,
  validateNativeTimerAction,
} from "./nativeClockAction.ts";

Deno.test("ZAD_NATIVE_ALARM flag defaults to OFF and blocks dispatch", () => {
  const prev = Deno.env.get(NATIVE_CLOCK_FLAG);
  try {
    Deno.env.delete(NATIVE_CLOCK_FLAG);
    assertEquals(nativeClockEnabled(), false);

    const res = buildNativeClockDispatch("اظبط المنبه ٧ الصبح");
    assertEquals(res.ok, false);
    if (!res.ok) assertEquals(res.reason, "flag_disabled");
  } finally {
    if (prev === undefined) Deno.env.delete(NATIVE_CLOCK_FLAG);
    else Deno.env.set(NATIVE_CLOCK_FLAG, prev);
  }
});

Deno.test("parses Arabic alarm commands (digits, fractions, AM/PM, labels, days)", () => {
  const r1 = parseNaturalClockCommand("اظبط المنبه ٧ الصبح");
  assert(r1.ok);
  assertEquals(r1.action, {
    action: SET_NATIVE_ALARM_ACTION,
    hour: 7,
    minute: 0,
    label: "منبّه زاد",
    days: [],
  });

  const r2 = parseNaturalClockCommand("صحّيني ٦ ونص للمدرسة");
  assert(r2.ok);
  assertEquals(r2.action, {
    action: SET_NATIVE_ALARM_ACTION,
    hour: 6,
    minute: 30,
    label: "المدرسة",
    days: [],
  });

  const r3 = parseNaturalClockCommand("اظبط منبه ٨ إلا ربع بالليل كل يوم");
  assert(r3.ok);
  assertEquals(r3.action.action, SET_NATIVE_ALARM_ACTION);
  if (r3.action.action === SET_NATIVE_ALARM_ACTION) {
    assertEquals(r3.action.hour, 19);
    assertEquals(r3.action.minute, 45);
    assertEquals(r3.action.days, [1, 2, 3, 4, 5, 6, 7]);
  }

  const r4 = parseNaturalClockCommand("منبه ٥ الفجر الخميس والجمعة");
  assert(r4.ok);
  assertEquals(r4.action.action, SET_NATIVE_ALARM_ACTION);
  if (r4.action.action === SET_NATIVE_ALARM_ACTION) {
    assertEquals(r4.action.hour, 5);
    assertEquals(r4.action.minute, 0);
    assertEquals(r4.action.label, "الفجر");
    assertEquals(r4.action.days, [4, 5]);
  }
});

Deno.test("parses cross-agent alarm request with targetMember and flags requiresAgentHandoff", () => {
  const dispatch = buildNativeClockDispatch("اظبط منبه لأحمد ٧ الصبح للمدرسة", { enabled: true });
  assert(dispatch.ok);
  assertEquals(dispatch.requiresAgentHandoff, true);
  assertEquals(dispatch.targetMember, "أحمد");
  assertEquals(dispatch.action.action, SET_NATIVE_ALARM_ACTION);
  if (dispatch.action.action === SET_NATIVE_ALARM_ACTION) {
    assertEquals(dispatch.action.hour, 7);
    assertEquals(dispatch.action.minute, 0);
    assertEquals(dispatch.action.label, "المدرسة");
  }

  const enDispatch = buildNativeClockDispatch("set alarm for Ahmed at 6:45 am for school", {
    enabled: true,
    knownMembers: ["Ahmed"],
  });
  assert(enDispatch.ok);
  assertEquals(enDispatch.requiresAgentHandoff, true);
  assertEquals(enDispatch.targetMember, "Ahmed");
  if (enDispatch.action.action === SET_NATIVE_ALARM_ACTION) {
    assertEquals(enDispatch.action.hour, 6);
    assertEquals(enDispatch.action.minute, 45);
    assertEquals(enDispatch.action.label, "school");
  }
});

Deno.test("parses Arabic & English timer commands into SET_NATIVE_TIMER", () => {
  const t1 = parseNaturalClockCommand("اظبط تايمر ١٠ دقايق للفرن");
  assert(t1.ok);
  assertEquals(t1.action, {
    action: SET_NATIVE_TIMER_ACTION,
    durationSeconds: 600,
    label: "الفرن",
  });

  const t2 = parseNaturalClockCommand("عدّاد ربع ساعة");
  assert(t2.ok);
  assertEquals(t2.action, {
    action: SET_NATIVE_TIMER_ACTION,
    durationSeconds: 900,
    label: "مؤقت زاد",
  });

  const t3 = parseNaturalClockCommand("set timer 1h 30m for roast");
  assert(t3.ok);
  assertEquals(t3.action, {
    action: SET_NATIVE_TIMER_ACTION,
    durationSeconds: 5400,
    label: "roast",
  });

  const t4 = parseNaturalClockCommand("تايمر ٤٥ ثانية");
  assert(t4.ok);
  assertEquals(t4.action, {
    action: SET_NATIVE_TIMER_ACTION,
    durationSeconds: 45,
    label: "مؤقت زاد",
  });
});

Deno.test("MethodChannel and FCM payloads match zad/alarm and nativeAlarm.ts contracts exactly", () => {
  // ISO 7 (Sunday) -> Calendar 1 (Sunday); ISO 1 (Monday) -> Calendar 2 (Monday)
  assertEquals(isoDayToCalendarDay(7), 1);
  assertEquals(isoDayToCalendarDay(1), 2);
  assertEquals(isoDayToCalendarDay(6), 7);

  const alarm = validateNativeAlarmAction({
    hour: 6,
    minute: 30,
    label: "الفجر",
    days: ["الجمعة", "الخميس"],
  });
  assert(alarm.ok);
  assertEquals(toMethodChannelCall(alarm.value), {
    channel: NATIVE_CLOCK_CHANNEL,
    method: "setAlarm",
    args: {
      hour: 6,
      minute: 30,
      label: "الفجر",
      days: [5, 6], // ISO [4=Thu, 5=Fri] -> Calendar [5=Thu, 6=Fri]
    },
  });
  assertEquals(toFcmClockPayload(alarm.value), {
    action: "SET_NATIVE_ALARM",
    hour: "6",
    minute: "30",
    label: "الفجر",
    days: "[4,5]",
  });

  const timer = validateNativeTimerAction({ durationSeconds: 600, label: "الفرن" });
  assert(timer.ok);
  assertEquals(toMethodChannelCall(timer.value), {
    channel: NATIVE_CLOCK_CHANNEL,
    method: "setTimer",
    args: {
      durationSeconds: 600,
      label: "الفرن",
    },
  });
  assertEquals(toFcmClockPayload(timer.value), {
    action: "SET_NATIVE_TIMER",
    durationSeconds: "600",
    label: "الفرن",
  });
});

Deno.test("strict bounds reject out-of-range hours, minutes, days, and timer durations", () => {
  assertEquals(validateNativeAlarmAction({ hour: 24, minute: 0, label: "x" }).ok, false);
  assertEquals(validateNativeAlarmAction({ hour: -1, minute: 0, label: "x" }).ok, false);
  assertEquals(validateNativeAlarmAction({ hour: 7, minute: 60, label: "x" }).ok, false);
  assertEquals(validateNativeAlarmAction({ hour: 7, minute: 15, label: "   " }).ok, false);
  assertEquals(validateNativeAlarmAction({ hour: 7, minute: 15, label: "x", days: [8] }).ok, false);

  assertEquals(validateNativeTimerAction({ durationSeconds: 0, label: "x" }).ok, false);
  assertEquals(validateNativeTimerAction({ durationSeconds: 86401, label: "x" }).ok, false);
  assertEquals(validateNativeTimerAction({ durationSeconds: 12.5, label: "x" }).ok, false);
  assertEquals(validateNativeTimerAction({ durationSeconds: 60, label: "" }).ok, false);

  const badCmd = parseNaturalClockCommand("تايمر 30 ساعة");
  assertEquals(badCmd.ok, false);
  if (!badCmd.ok) assertEquals(badCmd.reason, "invalid_duration");

  const nonClock = parseNaturalClockCommand("سجل مصروف ٥٠ جنيه لبن");
  assertEquals(nonClock.ok, false);
  if (!nonClock.ok) assertEquals(nonClock.reason, "not_clock_command");
});
