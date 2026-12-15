import { assertEquals } from "jsr:@std/assert@1";
import { quietReason, type Send } from "./quietReason.ts";

Deno.test("no match returns standard message", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T10:00:00Z",
      title: "تقويم اليوم",
      held: false,
      critical: false,
      priority: "normal",
    },
  ];
  const result = quietReason(sends, "رياضة", 5);
  assertEquals(result, "مالقيتش حاجة عن «رياضة» اتبعتت أو اتأجلت النهارده.");
});

Deno.test("held notification explains cap with Arabic-Indic digits", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T10:00:00Z",
      title: "اخبار الرياضة",
      held: true,
      critical: false,
      priority: "low",
    },
  ];
  const result = quietReason(sends, "رياضة", 5);
  assertEquals(
    result,
    "اتأجلت عشان وصلنا حد ٥ رسايل في اليوم، وهتلاقيها في ملخص المسا.",
  );
});

Deno.test("sent notification formats time with zero padding", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T09:05:00Z",
      title: "اخبار الرياضة",
      held: false,
      critical: false,
      priority: "normal",
    },
  ];
  const result = quietReason(sends, "رياضة", 3);
  assertEquals(result, "اتبعتت الساعة ٠٩:٠٥.");
});

Deno.test("critical wording is used even if held flag is set", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T14:30:00Z",
      title: "تنبيه هام جداً",
      held: true,
      critical: true,
      priority: "high",
    },
  ];
  const result = quietReason(sends, "تنبيه", 5);
  assertEquals(result, "اتبعتت فوراً الساعة ١٤:٣٠ لأنها مهمة.");
});

Deno.test("latest match wins by timestamp", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T08:00:00Z",
      title: "خبر عاجل",
      held: true,
      critical: false,
      priority: "low",
    },
    {
      at: "2026-03-30T16:45:00Z",
      title: "خبر عاجل 2",
      held: false,
      critical: false,
      priority: "normal",
    },
    {
      at: "2026-03-30T12:00:00Z",
      title: "خبر عاجل 3",
      held: true,
      critical: false,
      priority: "low",
    },
  ];
  const result = quietReason(sends, "خبر عاجل", 5);
  assertEquals(result, "اتبعتت الساعة ١٦:٤٥.");
});

Deno.test("case and space insensitive matching", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T11:20:00Z",
      title: "Weather Forecast Today",
      held: false,
      critical: false,
      priority: "normal",
    },
  ];
  const result = quietReason(sends, "  WEATHER  ", 5);
  assertEquals(result, "اتبعتت الساعة ١١:٢٠.");
});

Deno.test("Arabic-Indic digits in cap and time", () => {
  const sends: Send[] = [
    {
      at: "2026-03-30T04:02:00Z",
      title: "ملخص يومي",
      held: true,
      critical: false,
      priority: "low",
    },
  ];
  const result = quietReason(sends, "ملخص", 12);
  assertEquals(
    result,
    "اتأجلت عشان وصلنا حد ١٢ رسايل في اليوم، وهتلاقيها في ملخص المسا.",
  );
});
