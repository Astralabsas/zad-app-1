import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { agentTurnPayload, detectTextLanguage, resolveTurnLanguageFromState } from "./turnPayload.ts";

const base = { userId: "u", message: "m", history: [] };

Deno.test("a voice-note turn asks the brain for voice_mode", () => {
  assertEquals(agentTurnPayload({ ...base, voiceMode: true }).voice_mode, true);
});

Deno.test("a text turn does not send voice_mode and keeps the telegram source", () => {
  const p = agentTurnPayload(base);
  assertEquals("voice_mode" in p, false);
  assertEquals("language" in p, false);
  assertEquals(p.source, "telegram");
  assertEquals(p.confirm_writes, false);
});

Deno.test("agentTurnPayload emits language when provided", () => {
  const en = agentTurnPayload({ ...base, language: "en" });
  assertEquals(en.language, "en");
  const tr = agentTurnPayload({ ...base, language: "tr" });
  assertEquals(tr.language, "tr");
  const ar = agentTurnPayload({ ...base, language: "ar" });
  assertEquals(ar.language, "ar");
});

Deno.test("agentTurnPayload emits request_id only when non-empty", () => {
  assertEquals("request_id" in agentTurnPayload({ ...base, requestId: "" }), false);
  assertEquals("request_id" in agentTurnPayload({ ...base, requestId: "   " }), false);
  assertEquals(
    agentTurnPayload({ ...base, requestId: "telegram:123456:789" }).request_id,
    "telegram:123456:789",
  );
});

Deno.test("detectTextLanguage identifies short English, Turkish, and Arabic phrases", () => {
  assertEquals(detectTextLanguage("Paid 120 TRY for lunch"), "en");
  assertEquals(detectTextLanguage("Spent 50 TRY"), "en");
  assertEquals(detectTextLanguage("Balance"), "en");
  assertEquals(detectTextLanguage("Bugün 120 TL harcadım"), "tr");
  assertEquals(detectTextLanguage("دفعت 120 ليرة"), "ar");
  assertEquals(detectTextLanguage("جبت Concor 2.5"), "ar");
  assertEquals(detectTextLanguage("50 TRY"), null);
  assertEquals(detectTextLanguage("120"), null);
});

Deno.test("resolveTurnLanguageFromState falls back cleanly to uiLanguage and botDialect", () => {
  assertEquals(resolveTurnLanguageFromState({ text: "Spent 50 TRY", uiLanguage: "ar", botDialect: "EG" }), "en");
  assertEquals(resolveTurnLanguageFromState({ text: "50 TRY", uiLanguage: "en", botDialect: "EG" }), "en");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: "tr", botDialect: "EG" }), "tr");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: "ar-SA", preferredDialect: "TR", botDialect: "TR" }), "ar");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: null, preferredDialect: "TR", botDialect: "EN" }), "tr");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: null, botDialect: "TR" }), "tr");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: null, botDialect: "EN" }), "en");
  assertEquals(resolveTurnLanguageFromState({ text: "50", uiLanguage: null, botDialect: "EG" }), "ar");
});
