import { intentToolHints } from "./specialists.ts";
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { MANASIK_STEPS, manasikStep, MANASIK_INTENT } from "./manasikGuide.ts";

Deno.test("manasikGuide - step counts", () => {
  assertEquals(MANASIK_STEPS.umrah.length, 5);
  assertEquals(MANASIK_STEPS.hajj.length, 6);
});

Deno.test("manasikGuide - default step 1 text", () => {
  const res = manasikStep({ kind: "umrah" });
  assertStringIncludes(res, "العمرة، خطوة 1 من 5");
  assertStringIncludes(res, "الإحرام");
});

Deno.test("manasikGuide - last umrah step", () => {
  const res = manasikStep({ kind: "umrah", step: 5 });
  assertStringIncludes(res, "تقبّل الله.");
});

Deno.test("manasikGuide - all has 5 numbered lines for umrah", () => {
  const res = manasikStep({ kind: "umrah", step: "all" });
  const lines = res.split("\n").filter(l => /^\d+\./.test(l));
  assertEquals(lines.length, 5);
});

Deno.test("manasikGuide - bad kind", () => {
  assertEquals(manasikStep({ kind: "invalid" }), "مرفوض: عمرة ولا حج؟");
});

Deno.test("manasikGuide - invalid steps refused", () => {
  assertEquals(manasikStep({ kind: "umrah", step: 0 }), "مرفوض: الخطوات من 1 لـ5.");
  assertEquals(manasikStep({ kind: "umrah", step: 6 }), "مرفوض: الخطوات من 1 لـ5.");
  assertEquals(manasikStep({ kind: "umrah", step: 1.5 }), "مرفوض: الخطوات من 1 لـ5.");
});

Deno.test("manasikGuide - umrah tawaf and sai both say ٧", () => {
  assertStringIncludes(MANASIK_STEPS.umrah[1].body, "٧");
  assertStringIncludes(MANASIK_STEPS.umrah[3].body, "٧");
});

Deno.test("manasikGuide - every output ends with final line", () => {
  const suffix = "لو عندك عذر أو حالة خاصة، اسأل مرشد الحملة أو دار الإفتاء.";
  assert(manasikStep({ kind: "umrah" }).endsWith(suffix));
  assert(manasikStep({ kind: "hajj", step: "all" }).endsWith(suffix));
});

Deno.test("manasikGuide - intent positives and negatives", () => {
  // Positives
  assert(MANASIK_INTENT.test("مناسك"));
  assert(MANASIK_INTENT.test("خطوات العمره"));
  assert(MANASIK_INTENT.test("خطوات الحج"));
  assert(MANASIK_INTENT.test("ازاي اعمل عمره"));
  assert(MANASIK_INTENT.test("كيف اعتمر"));
  assert(MANASIK_INTENT.test("طريقه العمره"));
  assert(MANASIK_INTENT.test("طريقه الحج"));
  assert(MANASIK_INTENT.test("عايز اعرف مناسك الحج"));

  // Negatives
  assert(!MANASIK_INTENT.test("عمره 5 سنين"));
  assert(!MANASIK_INTENT.test("الحجم"));
  assert(!MANASIK_INTENT.test("حجز عمره"));
});

Deno.test("manasik_step is offered for a question and for the next step, not for ordinary talk", () => {
  assert(intentToolHints("إزاي أعمل عمرة؟").includes("manasik_step"));
  assert(intentToolHints("اللي بعده", manasikStep({ kind: "umrah" })).includes("manasik_step"));
  assert(intentToolHints("أيوه", "أهلاً بيك في مكة. لو جاي عمرة، أمشي معاك في المناسك خطوة بخطوة؟").includes("manasik_step"));
  assertEquals(intentToolHints("ابني عمره 5 سنين").includes("manasik_step"), false);
  assertEquals(intentToolHints("أيوه", "تحب أضيف العيش؟").includes("manasik_step"), false);
});
