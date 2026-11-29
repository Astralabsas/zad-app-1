// كتالوج «بار» SHEIN وعروض لوحته (zad_shein_products، zad_affiliate_offers) بيتكتبوا من service_role برّه العقل
// (shein-link-converter والمالك). العقل بيقراهم بس: أي insert/update/upsert/delete منه على الجداول دي بيفشّل التست.
import { assertEquals } from "jsr:@std/assert@1";
import { writesIn } from "../_schema/one_writer_test.ts";

const READ_ONLY_FOR_THE_BRAIN = ["zad_shein_products", "zad_affiliate_offers", "zad_shein_affiliate_config"];

Deno.test("zad-brain never writes the SHEIN catalog, the affiliate offers or the affiliate config directly", async () => {
  const found: Record<string, Record<string, number>> = {};
  for await (const e of Deno.readDir(new URL("./", import.meta.url))) {
    if (!e.isFile || !e.name.endsWith(".ts") || e.name.endsWith("_test.ts")) continue;
    const text = await Deno.readTextFile(new URL(`./${e.name}`, import.meta.url));
    for (const table of READ_ONLY_FOR_THE_BRAIN) {
      const n = writesIn(text, table);
      if (n > 0) (found[e.name] ??= {})[table] = n;
    }
  }
  assertEquals(found, {});
});

Deno.test("the brain reaches the SHEIN catalog only through the picks RPC, which stays service_role-only", async () => {
  const text = await Deno.readTextFile(new URL("./chatDeals.ts", import.meta.url));
  assertEquals(/\.from\("zad_shein_products"\)/.test(text), false);
  assertEquals(text.includes('rpc("zad_shein_picks_for"'), true);
});
