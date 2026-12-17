import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { detectDialectFromText, normalizeLockedLanguage, resolveDialect } from "../_shared/dialect.ts";
import { conversationProfile } from "./persona.ts";
import { buildChatSystemPrompt, groqSystemFor } from "./index.ts";

Deno.test("normalizeLockedLanguage normalizes ar/en/tr variants cleanly", () => {
  assertEquals(normalizeLockedLanguage("en"), "en");
  assertEquals(normalizeLockedLanguage("EN-US"), "en");
  assertEquals(normalizeLockedLanguage("ar-SA"), "ar");
  assertEquals(normalizeLockedLanguage("tr_TR"), "tr");
  assertEquals(normalizeLockedLanguage(""), undefined);
  assertEquals(normalizeLockedLanguage("fr"), undefined);
});

Deno.test("English turn '120 TRY coffee' with SA/EG profile resolves strictly to EN and emits strict EN lock", () => {
  assertEquals(detectDialectFromText("120 TRY coffee"), "EN");
  assertEquals(detectDialectFromText("Spent 450 TRY on coffee"), "EN");
  assertEquals(detectDialectFromText("Log 50 TRY taxi"), "EN");

  // Without lockedLanguage, English text beats country + TRY currency
  assertEquals(resolveDialect({ text: "120 TRY coffee", country: "SA", currency: "TRY" }), "EN");
  assertEquals(resolveDialect({ text: "120 TRY coffee", country: "EG", currency: "TRY" }), "EN");

  // With explicit lockedLanguage="en", SA/EG preferred dialect & currency never override EN
  const saProfile = conversationProfile("SA", {
    lockedLanguage: "en",
    preferred: "SA",
    text: "120 TRY coffee",
    currency: "TRY",
    city: "الرياض",
    region: "SA_NAJD",
  });
  assertEquals(saProfile.dialect, "EN");
  assertEquals(saProfile.locale, "en");
  assertEquals(saProfile.region, null);

  const egProfile = conversationProfile("EG", {
    lockedLanguage: "en",
    preferred: "EG",
    text: "120 TRY coffee",
    currency: "TRY",
  });
  assertEquals(egProfile.dialect, "EN");

  const snap = {
    country: "SA",
    currency: "TRY",
    locked_language: "en",
    dialect_hint_text: "120 TRY coffee",
    customer: { dialect: "SA", city: "الرياض", dialect_region: "SA_NAJD" },
  };
  const chatPrompt = buildChatSystemPrompt(snap);
  assertStringIncludes(chatPrompt, "LANGUAGE LOCK (MANDATORY — 100% ENGLISH)");
  assertStringIncludes(chatPrompt, "100% in English from first word to last word");
  assertStringIncludes(chatPrompt, "NEVER mix Arabic, Saudi, Egyptian, or Turkish words");
  assertStringIncludes(chatPrompt, "Final reminder (100% ENGLISH ONLY)");
  assert(!chatPrompt.includes("ممنوع الفصحى"), "EN prompt must not emit Arabic dialect block");

  const groqPrompt = groqSystemFor(snap);
  assertStringIncludes(groqPrompt, "LANGUAGE LOCK (MANDATORY — 100% ENGLISH)");
  assertStringIncludes(groqPrompt, "Final reminder (100% ENGLISH ONLY)");
});

Deno.test("Turkish lock and Arabic lock respect profile and block cross-language leaks", () => {
  const trSnap = {
    country: "SA",
    currency: "SAR",
    locked_language: "tr",
    dialect_hint_text: "Kahve 120 TRY",
    customer: { dialect: "SA" },
  };
  const trPrompt = buildChatSystemPrompt(trSnap);
  assertStringIncludes(trPrompt, "DİL KİLİDİ (ZORUNLU — %100 TÜRKÇE)");
  assertStringIncludes(trPrompt, "Son hatırlatma (%100 SADECE TÜRKÇE)");

  const arProfile = conversationProfile("TR", {
    lockedLanguage: "ar",
    preferred: "SA",
    text: "Concor 5mg",
    currency: "TRY",
  });
  assertEquals(arProfile.dialect, "SA");
  assert(arProfile.locale === "ar-SA");
});
