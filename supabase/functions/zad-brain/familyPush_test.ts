import { assert } from "jsr:@std/assert@1";
import { assertEquals } from "jsr:@std/assert@1";
import { familyAttention, familyChannel, familyDataOnly, familyPushText } from "./familyPush.ts";
import { deliveryOptions } from "./push.ts";
import { isUrgentPush, shouldSendQuiet } from "./quietPush.ts";

Deno.test("an SOS says so in the title", () => {
  assertEquals(
    familyPushText({ message_type: "SOS", message: "الرجاء الانتباه، حالة طوارئ!", alias: "أحمد" }),
    { title: "استغاثة من أحمد", body: "الرجاء الانتباه، حالة طوارئ!" },
  );
});

Deno.test("a child's request says whether it is pocket money or a purchase", () => {
  assertEquals(
    familyPushText({ message_type: "PURCHASE_REQUEST", message: "محتاج مصروف 50", metadata: '{"kind":"allowance"}', alias: "سلمى" })?.title,
    "سلمى طالب مصروف",
  );
  assertEquals(
    familyPushText({ message_type: "PURCHASE_REQUEST", message: "أحتاج 100 لشراء لعبة", metadata: "not json", alias: "سلمى" })?.title,
    "سلمى عايز يشتري حاجة",
  );
});

Deno.test("Zad's own lines and empty messages push nothing; long ones are cut", () => {
  assertEquals(familyPushText({ message_type: "TEXT", message: "تمام", sender_id: "zad_ai", alias: "زاد" }), null);
  assertEquals(familyPushText({ message_type: "TEXT", message: "   ", alias: "أحمد" }), null);
  const long = familyPushText({ message_type: "TEXT", message: "ا".repeat(300), alias: "" })!;
  assertEquals(long.title, "حد من العيلة في شات العيلة");
  assertEquals(long.body.length, 158);
});

Deno.test("الاستغاثة بقناتها، وأي رسالة تانية بقناة الشات، والحمولة بصوت واهتزاز", () => {
  assert(familyChannel("SOS") === "zad_sos");
  assert(familyChannel("TEXT") === "zad_family_chat");
  const o = deliveryOptions("zad_sos");
  assert(o.android.priority === "HIGH");
  assert(o.android.notification?.channel_id === "zad_sos");
  assert(o.android.notification?.default_vibrate_timings === true);
  assert(o.apns?.payload.aps.sound === "default");
  assert(!("apns" in deliveryOptions()));
});

Deno.test("الاستغاثة بتعدّي السقف وبتوصل بصوت الساعة ٣ الفجر، والشات العادي لأ", () => {
  const data = { route: "family" }, night = Date.parse("2026-12-19T01:00:00Z");
  const quiet = (type: string) =>
    shouldSendQuiet(night, "Africa/Cairo", { start: 22, end: 7 }, data, familyAttention(type)?.critical ?? false);
  assertEquals([isUrgentPush(data, familyAttention("SOS")?.critical), isUrgentPush(data, familyAttention("TEXT")?.critical)], [true, false]);
  assertEquals([quiet("SOS"), quiet("TEXT")], [false, true]);
});

Deno.test("the SOS is data-only so the app can ring it; the chat is not", () => {
  assert(familyDataOnly("SOS"));
  assert(!familyDataOnly("TEXT"));
  assert(!familyDataOnly(null));
});
