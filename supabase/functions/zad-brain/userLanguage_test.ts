import { assertEquals } from "jsr:@std/assert@1";
import { accountTimeZone, isValidTimeZone } from "./brainConsts.ts";
import { pickLanguage, userLanguage } from "./userLanguage.ts";

Deno.test("pickLanguage: ui_language first, then dialect, else Arabic", () => {
  assertEquals(pickLanguage("tr", "EG"), "tr");
  assertEquals(pickLanguage(null, "TR"), "tr");
  assertEquals(pickLanguage(null, "en"), "en");
  assertEquals(pickLanguage("xx", "SA"), "ar");
  assertEquals(pickLanguage(undefined, undefined), "ar");
});

// deno-lint-ignore no-explicit-any
const fake = (tables: Record<string, any>, rpcTz = "Africa/Cairo"): any => ({
  from: (t: string) => ({
    select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: tables[t] ?? null }) }) }),
  }),
  rpc: () => Promise.resolve({ data: rpcTz, error: null }),
});

Deno.test("userLanguage reads zad_users then profile", async () => {
  assertEquals(await userLanguage(fake({ zad_users: { ui_language: "en" } }), "u"), "en");
  assertEquals(await userLanguage(fake({ zad_customer_profile: { dialect: "TR" } }), "u"), "tr");
  assertEquals(await userLanguage(fake({}), "u"), "ar");
});

Deno.test("accountTimeZone: the chosen zone wins, a bad one falls back to the market", async () => {
  assertEquals(isValidTimeZone("America/New_York"), true);
  assertEquals(isValidTimeZone("Mars/Base"), false);
  assertEquals(await accountTimeZone(fake({ zad_users: { country: "EG", timezone: "America/New_York" } }), "u"), "America/New_York");
  assertEquals(await accountTimeZone(fake({ zad_users: { country: "SA", timezone: "Mars/Base" } }, "Asia/Riyadh"), "u"), "Asia/Riyadh");
  assertEquals(await accountTimeZone(fake({ zad_users: { country: "SA", timezone: null } }, "Asia/Riyadh"), "u"), "Asia/Riyadh");
});
