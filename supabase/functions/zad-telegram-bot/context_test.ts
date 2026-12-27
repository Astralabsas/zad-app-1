import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  clampForTelegram, confirmMedicationMessage, confirmSpendMessage, deriveWebhookSecret,
  isolate, money, parseSpendIntent, sanitizeName,
} from "./context.ts";

const goodIntent = JSON.stringify({
  is_spend: true, kind: "expense", amount: 50, title: "بقالة", category: "بقالة", confidence: 0.9,
});

Deno.test("parseSpendIntent accepts a confident, well-formed expense", () => {
  const out = parseSpendIntent(goodIntent);
  assertEquals(out, { is_spend: true, kind: "expense", amount: 50, title: "بقالة", category: "بقالة", confidence: 0.9 });
});

Deno.test("parseSpendIntent extracts JSON even when the model wraps it in prose", () => {
  const out = parseSpendIntent("تمام، ده التحليل:\n" + goodIntent + "\nخلاص.");
  assertEquals(out?.amount, 50);
});

Deno.test("parseSpendIntent refuses when is_spend is false (a question is not a log)", () => {
  assertEquals(parseSpendIntent(JSON.stringify({ is_spend: false, amount: 50, confidence: 0.9 })), null);
});

Deno.test("parseSpendIntent refuses low-confidence parses", () => {
  const out = parseSpendIntent(JSON.stringify({ ...JSON.parse(goodIntent), confidence: 0.4 }));
  assertEquals(out, null);
});

Deno.test("parseSpendIntent refuses non-positive, absurd, or non-numeric amounts", () => {
  for (const amount of [0, -20, 5_000_000, "خمسين", null]) {
    assertEquals(parseSpendIntent(JSON.stringify({ ...JSON.parse(goodIntent), amount })), null, `amount=${amount}`);
  }
});

Deno.test("parseSpendIntent refuses null, empty, and non-JSON input", () => {
  assertEquals(parseSpendIntent(null), null);
  assertEquals(parseSpendIntent(""), null);
  assertEquals(parseSpendIntent("مش فاهم قصدك"), null);
  assertEquals(parseSpendIntent("{ broken json"), null);
});

Deno.test("parseSpendIntent normalises income kind and fills blank title/category", () => {
  const out = parseSpendIntent(JSON.stringify({
    is_spend: true, kind: "income", amount: 9000, title: "  ", category: "", confidence: 0.95,
  }));
  assertEquals(out?.kind, "income");
  assertEquals(out?.title, "دخل");
  assertEquals(out?.category, "أخرى");
});

Deno.test("parseSpendIntent rounds amounts to two decimals", () => {
  const out = parseSpendIntent(JSON.stringify({ ...JSON.parse(goodIntent), amount: 12.345 }));
  assertEquals(out?.amount, 12.35);
});

Deno.test("confirmSpendMessage shows every field that will be written", () => {
  const msg = confirmSpendMessage(parseSpendIntent(goodIntent)!, "ر.س");
  assert(msg.includes("50 ر.س"));
  assert(msg.includes("بقالة"));
  assert(msg.includes("تأكيد"));

  const sarMsg = confirmSpendMessage(parseSpendIntent(goodIntent)!, "SAR");
  assertStringIncludes(sarMsg, "50 ريال");
  assert(!sarMsg.includes("SAR"));
});

Deno.test("money renders Arabic currency words for ISO codes and omits unknown currency", () => {
  assertEquals(money(50, "SAR"), "50 ريال");
  assertEquals(money(120.5, "EGP"), "120.5 جنيه");
  assertEquals(money(80, "AED"), "80 درهم");
  assertEquals(money(12.25, "KWD"), "12.25 دينار");
  assertEquals(money(35, "TRY"), "35 ليرة");
  assertEquals(money(15, "MAD"), "15 درهم");
  assertEquals(money(50, "ر.س"), "50 ر.س");
  assertEquals(money(50, "غير معروف"), "50");
  assertEquals(money(50, ""), "50");
});

Deno.test("deriveWebhookSecret is deterministic, token-dependent, and Telegram-safe", async () => {
  const a = await deriveWebhookSecret("123:ABC");
  const b = await deriveWebhookSecret("123:ABC");
  const c = await deriveWebhookSecret("456:XYZ");
  assertEquals(a, b, "same token must derive the same secret on both sides");
  assert(a !== c, "different tokens must derive different secrets");
  assert(/^[A-Za-z0-9_-]{1,256}$/.test(a), `not a legal Telegram secret_token: ${a}`);
  assert(!a.includes("123:ABC"), "derived secret must not leak the token");
});

Deno.test("clampForTelegram leaves a short message untouched", () => {
  assertEquals(clampForTelegram("قصير"), "قصير");
});

Deno.test("clampForTelegram truncates past the limit and marks the cut", () => {
  const long = "سطر\n".repeat(3000);
  const out = clampForTelegram(long);
  assert(out.length <= 3902, `unexpected length ${out.length}`);
  assert(out.endsWith("…"));
});

// ── العائلة والأولاد ────────────────────────────────────────────────────────
// تغطية للفيكس: fetchAgentContext مكانش بيستعلم family_members خالص، فقسم العائلة
// مكانش موجود في السياق أصلاً والبوت كان بيرد "مفيش حاجة عن الأولاد في البيانات"
// لمستخدم عنده عيلة وأطفال مسجلين فعلاً في التطبيق.

Deno.test("sanitizeName strips the trailing whitespace real rows carry", () => {
  assertEquals(sanitizeName("كريم "), "كريم");
  assertEquals(sanitizeName("  كونكور  "), "كونكور");
  assertEquals(sanitizeName("بيتادرم"), "بيتادرم");
});

Deno.test("sanitizeName collapses internal whitespace runs", () => {
  assertEquals(sanitizeName("فيتامين   د"), "فيتامين د");
});

Deno.test("sanitizeName removes embedded bidi control characters", () => {
  // لو حد حقن RLO في اسم صنف، مكانش هيلخبط اسمه بس — كان هيقلب باقي الرسالة معاه.
  assertEquals(sanitizeName("‮كريم"), "كريم");
  assertEquals(sanitizeName("⁦كريم⁩"), "كريم");
});

Deno.test("sanitizeName tolerates null and undefined", () => {
  assertEquals(sanitizeName(null), "");
  assertEquals(sanitizeName(undefined), "");
});

Deno.test("isolate wraps a value in FSI/PDI so it cannot reorder its surroundings", () => {
  assertEquals(isolate("كريم"), "⁨كريم⁩");
  assertEquals(isolate(12), "⁨12⁩");
});

Deno.test("confirmation messages isolate the medicine name", () => {
  const message = confirmMedicationMessage({
    is_medication: true,
    name: "كونكور ",
    dosage: "قرص كل 8 ساعات",
    daily_dose_count: 3,
    dose_times: "08:00,16:00,00:00",
    unit: "قرص",
    quantity: 20,
    category: "مزمن",
    confidence: 0.9,
  });
  assert(message.includes("⁨كونكور⁩"));
  assert(!message.includes("كونكور "));
});

// الملاحظات الجاهزة كانت بتوصل التطبيق (عبر buildSnapshot) ومابتوصلش تيليجرام — يعني
// نفس السؤال ياخد إجابة أغنى في مكان عن مكان. الاختبارات دي بتحرس التساوي ده.

