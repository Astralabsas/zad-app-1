// برومبتات رؤية المخزون والدوا ببلد العميل بدل «Saudi» ثابتة (visionPrompts.ts، طلب المالك ٢٠٢٦-١٠-١١).
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { inventoryPrompt, marketSentence, medicinePrompt, medicineSchedule } from "./visionPrompts.ts";

Deno.test("vision: the customer's own country, or an Arab country when unknown — never a fixed Saudi", () => {
  assertStringIncludes(marketSentence("EG"), "lives in Egypt");
  assertStringIncludes(marketSentence("sa"), "lives in Saudi Arabia");
  assertStringIncludes(marketSentence("AE"), "the United Arab Emirates");
  for (const unknown of [null, undefined, "", "XX", "مصر"]) assertStringIncludes(marketSentence(unknown), "an Arab country");
  for (const p of [inventoryPrompt("EG"), medicinePrompt("EG"), inventoryPrompt(null), medicinePrompt(null)]) {
    assert(!/Saudi household|Saudi family/.test(p));
  }
  assertStringIncludes(medicinePrompt("EG"), "lives in Egypt");
});

Deno.test("vision: the rest of both prompts is the contract it was", () => {
  const inv = inventoryPrompt("EG");
  assertStringIncludes(inv, "never invent a product just to avoid an empty list");
  assertStringIncludes(inv, "البقالة، الخضار، الفواكه، اللحوم، الألبان، المشروبات، العناية، أخرى");
  assertStringIncludes(inv, "{\"items\":[{\"name\":\"\",\"quantity\":1.0,\"unit\":\"قطعة\",\"category\":\"الألبان\"}]}");
  const med = medicinePrompt("SA");
  assertStringIncludes(med, "`expiry_date`");
  assertStringIncludes(med, "'عام'، 'مسكن'، 'مضاد حيوي'، 'فيتامين'، 'مزمن'");
  assertStringIncludes(med, "\"daily_dose_count\":null,\"suggested_times\":[]");
});

Deno.test("vision: the medicine prompt never asks for a schedule of the model's own", () => {
  const med = medicinePrompt("EG");
  assertStringIncludes(med, "NEVER recommend, infer or invent a dose schedule");
  assert(!/default 1[^)]*\. 9\.|Recommended daily dose|08:00|20:00/.test(med));
});

Deno.test("vision: nothing read means null and [] — never once a day, never 09:00", () => {
  for (const none of [{}, { daily_dose_count: null, suggested_times: null }, { daily_dose_count: 0, suggested_times: [] },
    { daily_dose_count: "2", suggested_times: "09:00" }, { daily_dose_count: 99, suggested_times: ["soon", "24:00", 8] }]) {
    assertEquals(medicineSchedule(none), { daily_dose_count: null, suggested_times: [] });
  }
  assertEquals(medicineSchedule({ daily_dose_count: 2, suggested_times: ["20:00", "8:00", "20:00"] }),
    { daily_dose_count: 2, suggested_times: ["08:00", "20:00"] });
});
