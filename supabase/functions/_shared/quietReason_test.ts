import { assertEquals } from "jsr:@std/assert@1";
import { quietReason, Send } from "./quietReason.ts";

Deno.test("no match", () => {
  const sends: Send[] = [
    { at: "2025-01-15T10:00:00Z", title: "تذكير بالاجتماع", held: false, critical: false, priority: "normal" },
  ];
  const res = quietReason(sends, "مشروع", 5);
  assertEquals(res, "مالقيتش حاجة عن «مشروع» اتبعتت أو اتأجلت النهارده.");
});

Deno.test("held", () => {
  const sends: Send[] = [
    { at: "2025-01-15T10:00:00Z", title: "تحديث المشروع", held: true, critical: false, priority: "low" },
  ];
  const res = quietReason(sends, "المشروع", 5);
  assertEquals(res, "اتأجلت عشان وصلنا حد ٥ رسايل في اليوم، وهتلاقيها في ملخص المسا.");
});

Deno.test("sent with time padding", () => {
  const sends: Send[] = [
    { at: "2025-01-15T09:05:00Z", title: "تقرير الصباح", held: false, critical: false, priority: "normal" },
  ];
  const res = quietReason(sends, "تقرير", 3);
  assertEquals(res, "اتبعتت الساعة ٠٩:٠٥.");
});

Deno.test("critical wording", () => {
  const sends: Send[] = [
    { at: "2025-01-15T14:30:00Z", title: "تنبيه أمني هام", held: false, critical: true, priority: "high" },
  ];
  const res = quietReason(sends, "تنبيه", 5);
  assertEquals(res, "اتبعتت فوراً الساعة ١٤:٣٠ لأنها مهمة.");
});

Deno.test("latest match wins", () => {
  const sends: Send[] = [
    { at: "2025-01-15T08:00:00Z", title: "تحديث النظام القديم", held: true, critical: false, priority: "low" },
    { at: "2025-01-15T12:00:00Z", title: "تحديث النظام الجديد", held: false, critical: false, priority: "normal" },
    { at: "2025-01-15T10:00:00Z", title: "تحديث النظام الأوسط", held: true, critical: false, priority: "low" },
  ];
  const res = quietReason(sends, "تحديث النظام", 5);
  assertEquals(res, "اتبعتت الساعة ١٢:٠٠.");
});

Deno.test("case/space-insensitive topic", () => {
  const sends: Send[] = [
    { at: "2025-01-15T16:00:00Z", title: "Weekly Sync Report", held: false, critical: false, priority: "normal" },
  ];
  const res = quietReason(sends, "  weekly sync  ", 5);
  assertEquals(res, "اتبعتت الساعة ١٦:٠٠.");
});

Deno.test("Arabic-Indic digits in cap and time", () => {
  const sendsHeld: Send[] = [
    { at: "2025-01-15T07:09:00Z", title: "رسالة مؤجلة", held: true, critical: false, priority: "low" },
  ];
  const resHeld = quietReason(sendsHeld, "رسالة", 10);
  assertEquals(resHeld, "اتأجلت عشان وصلنا حد ١٠ رسايل في اليوم، وهتلاقيها في ملخص المسا.");

  const sendsSent: Send[] = [
    { at: "2025-01-15T07:09:00Z", title: "رسالة مرسلة", held: false, critical: false, priority: "normal" },
  ];
  const resSent = quietReason(sendsSent, "رسالة", 10);
  assertEquals(resSent, "اتبعتت الساعة ٠٧:٠٩.");
});
