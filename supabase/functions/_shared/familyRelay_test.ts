import { assertEquals } from "jsr:@std/assert@1";
import { decideRelay, type FamilyPartner, pantryAnswer, resolvePartner } from "./familyRelay.ts";

const p = (id: string, alias: string | null, role: string | null = "member", chatId: number | null = null): FamilyPartner => ({
  userId: id, memberId: `m-${id}`, alias, role, chatId,
});

Deno.test("resolvePartner: single partner with no hint is the partner", () => {
  const r = resolvePartner([p("1", "بسمة")], "");
  assertEquals(r.kind, "ok");
});

Deno.test("resolvePartner: no partners is none", () => {
  assertEquals(resolvePartner([], "بسمة").kind, "none");
});

Deno.test("resolvePartner: no hint with several partners is ambiguous, never a guess", () => {
  assertEquals(resolvePartner([p("1", "بسمة"), p("2", "جمال")], null).kind, "ambiguous");
});

Deno.test("resolvePartner: alias match ignores hamza forms", () => {
  const r = resolvePartner([p("1", "أحمد"), p("2", "جمال")], "احمد");
  assertEquals(r.kind === "ok" && r.partner.userId, "1");
});

Deno.test("resolvePartner: two with the same alias are ambiguous", () => {
  const r = resolvePartner([p("1", "سلمى"), p("2", "سلمى"), p("3", "جمال")], "سلمى");
  assertEquals(r.kind, "ambiguous");
  assertEquals(r.kind === "ambiguous" && r.candidates.length, 2);
});

Deno.test("resolvePartner: kin word matches the household role, once", () => {
  const one = resolvePartner([p("1", null, "mother"), p("2", "جمال", "father")], "ماما");
  assertEquals(one.kind === "ok" && one.partner.userId, "1");
  const two = resolvePartner([p("1", null, "mother"), p("2", null, "mother")], "ماما");
  assertEquals(two.kind, "ambiguous");
});

Deno.test("resolvePartner: unknown hint is none", () => {
  assertEquals(resolvePartner([p("1", "بسمة")], "خالد").kind, "none");
});

const ok = resolvePartner([p("1", "بسمة")], "بسمة");

Deno.test("decideRelay: send when allowed and under the cap", () => {
  assertEquals(decideRelay({ partner: ok, pantryGranted: null, dailyCount: 11, cap: 12 }), "send");
  assertEquals(decideRelay({ partner: ok, pantryGranted: true, dailyCount: 0, cap: 12 }), "send");
});

Deno.test("decideRelay: pantry without consent is not_allowed, even under the cap", () => {
  assertEquals(decideRelay({ partner: ok, pantryGranted: false, dailyCount: 0, cap: 12 }), "not_allowed");
});

Deno.test("decideRelay: at the cap is capped", () => {
  assertEquals(decideRelay({ partner: ok, pantryGranted: null, dailyCount: 12, cap: 12 }), "capped");
});

Deno.test("decideRelay: no partner and ambiguous win over everything else", () => {
  assertEquals(decideRelay({ partner: { kind: "none" }, pantryGranted: false, dailyCount: 99, cap: 12 }), "no_partner");
  const amb = resolvePartner([p("1", "سلمى"), p("2", "سلمى")], "سلمى");
  assertEquals(decideRelay({ partner: amb, pantryGranted: false, dailyCount: 99, cap: 12 }), "ambiguous");
});

Deno.test("pantryAnswer: available only with a positive quantity", () => {
  const rows = [{ item_name: "أرز", quantity: 2 }, { item_name: "سكر", quantity: 0 }, { item_name: "زيت", quantity: null }];
  assertEquals(pantryAnswer(rows, "الأرز"), "available");
  assertEquals(pantryAnswer(rows, "ارز"), "available");
  assertEquals(pantryAnswer(rows, "سكر"), "missing");
  assertEquals(pantryAnswer(rows, "زيت"), "missing");
  assertEquals(pantryAnswer(rows, "عدس"), "missing");
  assertEquals(pantryAnswer(rows, "  "), "missing");
});
