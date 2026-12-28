import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  botDialectFor, chatBotDialect, formatRenewalAlert, lastWordsOf, localizeBotText, localizeRealtimePush,
} from "./botDialect.ts";
import { money } from "./context.ts";
import { PDF_IN_APP, PLACE_FAILED, PLACE_OF_CHILD, PLACE_SAVED, SEND_AS_PHOTO, UNREADABLE_KIND } from "./incomingFile.ts";
import { bindingReply } from "./telegram.ts";

Deno.test("fixed bot messages speak the customer's dialect", () => {
  assertEquals(localizeBotText("تمام، ملغيته", "GULF"), "تمام، ألغيته");
  assertEquals(localizeBotText("مفيش تنبيهات معلقة دلوقتي", "LEVANT"), "ما في تنبيهات معلقة هلق");
  assertEquals(localizeBotText("حصلت مشكلة، جرب تاني.", "EN"), "Something went wrong, try again.");
  assertEquals(localizeBotText("تمام، ملغيته", "EG"), "تمام، ملغيته");
});

Deno.test("messages with names keep the name and only the fixed part changes", () => {
  assertEquals(localizeBotText("اتسجل: ‏قهوة‏ — ‏50 ر.س‏", "GULF"), "انسجل: ‏قهوة‏ — ‏50 ر.س‏");
  const med = localizeBotText("اتسجل: بنادول — المواعيد: 08:00\nهتلاقي التذكير شغال في التطبيق بعد أول فتح.", "EN");
  assert(med.startsWith("Logged: بنادول — times: 08:00"));
});

Deno.test("brain replies are never rewritten — only exact fixed messages match", () => {
  const brain = "أبشر، سجلت لك القهوة ومصروفك اليوم باقي ١٢٠ — ولا يهمك مش هتتحسب مرتين";
  assertEquals(localizeBotText(brain, "LEVANT"), brain);
});

Deno.test("dialect families map to the bot's variants", () => {
  assertEquals(botDialectFor("SA"), "GULF");
  assertEquals(botDialectFor("IQ"), "GULF");
  assertEquals(botDialectFor("LEVANT"), "LEVANT");
  assertEquals(botDialectFor("TN"), "MAGHREB");
  assertEquals(botDialectFor("TR"), "TR");
  assertEquals(botDialectFor("EG"), "EG");
});

Deno.test("every fixed ctx.reply message in index.ts has dialect variants (new ones must be added)", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const literals = [...src.matchAll(/ctx\.reply\("((?:[^"\\]|\\.)*)"/g)].map((m) => m[1]);
  const merged = [...src.matchAll(/ctx\.reply\(resolved\.already_resolved \? "([^"]+)" : "([^"]+)"\)/g)].flatMap((m) => [m[1], m[2]]);
  const missing = [...new Set([...literals, ...merged])].filter((t) => localizeBotText(t, "EN") === t);
  assertEquals(missing, []);
});

Deno.test("an English Telegram UI never outranks the account's country", () => {
  // The owner's chat, 2026-09-29: Egyptian account, phone in English, got English replies.
  assertEquals(chatBotDialect({ country: "EG", currency: "EGP", uiEnglish: true }), "EG");
  assertEquals(chatBotDialect({ currency: "SAR", uiEnglish: true }), "GULF");
  assertEquals(chatBotDialect({ preferred: "LEVANT", uiEnglish: true }), "LEVANT");
});

Deno.test("an English Telegram UI decides only when nothing else is known", () => {
  assertEquals(chatBotDialect({ uiEnglish: true }), "EN");
  assertEquals(chatBotDialect({}), "EG");
  assertEquals(chatBotDialect({ text: "How much did I spend this week and what is left" }), "EN");
});

Deno.test("Turkish users, currency, and text route to TR", () => {
  assertEquals(chatBotDialect({ preferred: "TR" }), "TR");
  assertEquals(chatBotDialect({ country: "TR" }), "TR");
  assertEquals(chatBotDialect({ currency: "TRY" }), "TR");
  assertEquals(chatBotDialect({ country: "TR", currency: "TRY", uiEnglish: true }), "TR");
  assertEquals(chatBotDialect({ text: "Bugün kahve için 50 TL harcadım, ne kadar kaldı?" }), "TR");
});

Deno.test("Turkish localization translates fixed phrases, prefixes, and medicine reminders", () => {
  assertEquals(localizeBotText("تمام، معاك", "TR"), "Tamam, anlaşıldı");
  assertEquals(localizeBotText("تمام، ملغيته", "TR"), "Tamam, iptal edildi");
  assertEquals(localizeBotText("حصلت مشكلة، جرب تاني.", "TR"), "Bir sorun oluştu, tekrar deneyin.");
  assertEquals(localizeBotText("اتسجل: ‏قهوة‏ — ‏50 ر.س‏", "TR"), "Kaydedildi: ‏قهوة‏ — ‏50 ر.س‏");
  assertEquals(localizeBotText("تنفذ: شراء", "TR"), "Tamamlandı: شراء");

  const med = localizeBotText("اتسجل: بنادول — المواعيد: 08:00\nهتلاقي التذكير شغال في التطبيق بعد أول فتح.", "TR");
  assert(med.startsWith("Kaydedildi: بنادول — saatler: 08:00"));
  assert(med.endsWith("\nUygulamayı bir sonraki açışınızda hatırlatıcıyı çalışır durumda bulacaksınız."));
});

Deno.test("every fixed ctx.reply message in index.ts has a Turkish dialect variant", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const literals = [...src.matchAll(/ctx\.reply\("((?:[^"\\]|\\.)*)"/g)].map((m) => m[1]);
  const merged = [...src.matchAll(/ctx\.reply\(resolved\.already_resolved \? "([^"]+)" : "([^"]+)"\)/g)].flatMap((m) => [m[1], m[2]]);
  const missing = [...new Set([...literals, ...merged])].filter((t) => localizeBotText(t, "TR") === t);
  assertEquals(missing, []);
});

Deno.test("a photo, a voice note or a button keeps the language the customer writes in", () => {
  // The owner, 2026-12-24: writes Arabic, got English.
  const saved = [{ text: "[داس على زرار «أكد»]" }, { text: "50" }, { text: "ايجار البيت احذفها" }, { text: "hello there my friend" }];
  const text = lastWordsOf(saved);
  assertEquals(text, "ايجار البيت احذفها");
  assertEquals(chatBotDialect({ text, uiEnglish: true }), "EG");
  assertEquals(chatBotDialect({ text, country: "TR", currency: "TRY" }), "EG");
  assertEquals(chatBotDialect({ text: lastWordsOf([{ text: "how much is left this month" }]), country: "SA" }), "EN");
  assertEquals(lastWordsOf(null), null);
});

Deno.test("an Arabic account in Turkey never leaks Turkish on Telegram, and Turkish accounts still get Turkish", () => {
  assertEquals(chatBotDialect({ uiLanguage: "ar", country: "TR", currency: "TRY" }), "EG");
  assertEquals(chatBotDialect({ uiLanguage: "ar-SA", country: "TR", currency: "TRY" }), "EG");
  assertEquals(chatBotDialect({ uiLanguage: "ar", preferred: "SA", country: "TR", currency: "TRY" }), "GULF");
  assertEquals(chatBotDialect({ uiLanguage: "ar", text: "Concor 2.5", country: "TR", currency: "TRY" }), "EG");
  assertEquals(chatBotDialect({ uiLanguage: "ar", text: "50 TRY", country: "TR", currency: "TRY" }), "EG");
  assertEquals(chatBotDialect({ uiLanguage: "tr", text: "ايجار البيت احذفها", country: "TR" }), "EG");
  assertEquals(chatBotDialect({ uiLanguage: "tr", country: "SA", currency: "SAR" }), "TR");
  assertEquals(chatBotDialect({ uiLanguage: "en", country: "SA", currency: "SAR" }), "EN");
});

Deno.test("bindingReply avoids MSA «تم بنجاح» and localizes cleanly across dialects", () => {
  const bound = bindingReply("bound");
  assert(!bound.includes("بنجاح"));
  assertEquals(localizeBotText(bound, "GULF"), "تم الربط. اختر من تحت:");
  assertEquals(localizeBotText(bound, "EN"), "Linked. Pick from below:");
  assertEquals(localizeBotText(bound, "TR"), "Bağlandı. Aşağıdan seçin:");
});

Deno.test("localizeBotText converts ISO currency codes to Arabic words for Arabic dialects and keeps codes for EN and TR", () => {
  assertEquals(localizeBotText("اتسجل: Milk — " + money(30, "EGP"), "EN"), "Logged: Milk — 30 EGP");
  assertEquals(localizeBotText("اتسجل: Milk — " + money(30, "EGP"), "TR"), "Kaydedildi: Milk — 30 EGP");
  assertEquals(localizeBotText("اتسجل: لبن — " + money(30, "EGP"), "EG"), "اتسجل: لبن — 30 جنيه");
  assertEquals(localizeBotText("اتسجل: لبن — " + money(30, "SAR"), "GULF"), "انسجل: لبن — 30 ريال");
});

Deno.test("localizeRealtimePush turns raw ISO currency codes into Arabic words and rewords Saudi wording only on transaction lines", () => {
  const sqlTxn = "مصروف: مية — 50 SAR\nفاضل 450 من 1000 SAR — 15 يوم";
  const sa = localizeRealtimePush(sqlTxn, "SA");
  assertStringIncludes(sa, "مصروف: مية — 50 ريال");
  assertStringIncludes(sa, "باقي 450 من 1000 ريال — 15 يوم");
  assert(!sa.includes("SAR"));

  const eg = localizeRealtimePush("مصروف الدورة: 900 من 1000 EGP (90%)، وفاضل 5 يوم.", "EG");
  assertStringIncludes(eg, "900 من 1000 جنيه");
  assert(!eg.includes("EGP"));

  // A person's own words inside an untyped payload are never rewritten for Saudi/Gulf accounts.
  const errandMsg = "مهمة جديدة من كريم: هات العيش النهارده وانت راجع";
  assertEquals(localizeRealtimePush(errandMsg, "SA"), errandMsg);

  // Explicit typed sender payloads still go through wordNotice.
  const saTyped = localizeRealtimePush(
    "من هنا للمرتب خلّي الصرف على الضروري بس، لو عايز نعيد توزيع الأيام الباقية قولّي.",
    "SA",
    [],
  );
  assertStringIncludes(saTyped, "تبي");
  assertStringIncludes(saTyped, "قل لي");

  // Non-Arabic accounts do not get Arabic currency rewriting on untyped payloads.
  assertEquals(localizeRealtimePush("Spent 50 SAR", "EN"), "Spent 50 SAR");
});

Deno.test("formatRenewalAlert uses Arabic currency words and natural dialect phrasing without MSA", () => {
  const saSub = formatRenewalAlert("subscription", "نتفلكس", 45, "SAR", 0, "SA");
  assertStringIncludes(saSub, "نتفلكس");
  assertStringIncludes(saSub, "يتجدد اليوم");
  assertStringIncludes(saSub, "45 ريال");
  assert(!saSub.includes("SAR"));

  const saOb = formatRenewalAlert("obligation", "إيجار", 2500, "SAR", 3, "SA");
  assertStringIncludes(saOb, "موعده بعد 3 أيام");
  assertStringIncludes(saOb, "2500 ريال");
  assert(!saOb.includes("خلال"));

  const egSub = formatRenewalAlert("subscription", "إنترنت", 300, "EGP", 2, "EG");
  assertStringIncludes(egSub, "بيتجدد بعد يومين");
  assertStringIncludes(egSub, "300 جنيه");

  assertStringIncludes(formatRenewalAlert("subscription", "Netflix", 45, "SAR", 0, "EN"), "renews today (45 SAR)");
  assertStringIncludes(formatRenewalAlert("obligation", "Kira", 5000, "TRY", 1, "TR"), "yarın ödenmeli (5000 TRY)");
});

Deno.test("what the bot says about a place, a file or the photo limit is in every dialect", async () => {
  const limits = [...(await Deno.readTextFile(new URL("./entitlement.ts", import.meta.url))).matchAll(/^const IMAGES_\w+ = "([^"]+)";/gm)].map((m) => m[1]);
  assertEquals(limits.length, 4);
  for (const text of [PDF_IN_APP, SEND_AS_PHOTO, UNREADABLE_KIND, PLACE_SAVED, PLACE_OF_CHILD, PLACE_FAILED, ...limits]) {
    for (const d of ["GULF", "LEVANT", "MAGHREB", "EN", "TR"] as const) assert(localizeBotText(text, d) !== text, `${d}: ${text}`);
    for (const d of ["EN", "TR"] as const) assert(!/[\u0600-\u06FF]/.test(localizeBotText(text, d)), `Arabic left in ${d}: ${text}`);
  }
});

Deno.test("a closed proposal is not blamed on the person who typed «أكد», in every dialect", () => {
  const text = "العملية دي اتقفلت من قبل من غير تسجيل. لو لسه عايز تسجلها، ابعتلي المبلغ والمكان.";
  assertEquals(localizeBotText(text, "EG"), text);
  assertEquals(localizeBotText(text, "GULF"), "العملية هذي انقفلت من قبل بدون تسجيل. إذا لسه تبي تسجلها، أرسل لي المبلغ والمكان.");
});
