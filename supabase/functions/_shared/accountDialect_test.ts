import { assertEquals } from "jsr:@std/assert@1";
import { accountDialect } from "./notifyWording.ts";

// A made-up account in Saudi Arabia with no stored dialect.
const account = (ui_language: string | null, said: string[]) => ({
  from: (table: string) => {
    const rows = table === "zad_chat_turns" ? [...said].map((text) => ({ role: "user", text })) : [];
    const one = table === "zad_users" ? { ui_language, country: "SA", currency: "SAR" } : null;
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_, key) =>
        key === "then"
          ? (done: (v: unknown) => unknown) => done({ data: rows, error: null })
          : key === "maybeSingle"
          ? () => Promise.resolve({ data: one, error: null })
          : () => q,
    });
    return q;
  },
  // deno-lint-ignore no-explicit-any
}) as any;

const EGYPTIAN = "انا عايز اعرف صرفت كام دلوقتي";

Deno.test("a notice hears the customer's own words, as the chat does", async () => {
  assertEquals(await accountDialect(account(null, [EGYPTIAN]), "u"), "EG");
  assertEquals(await accountDialect(account("ar", [EGYPTIAN]), "u"), "EG");
  assertEquals(await accountDialect(account(null, []), "u"), "SA");
});

Deno.test("the app language comes first, and an Arabic message is still answered in Arabic", async () => {
  assertEquals(await accountDialect(account("en", []), "u"), "EN");
  assertEquals(await accountDialect(account("en", [EGYPTIAN]), "u"), "EN");
  assertEquals(await accountDialect(account("en", []), "u", EGYPTIAN), "EG");
});
