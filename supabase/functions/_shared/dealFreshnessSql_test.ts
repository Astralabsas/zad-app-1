// بوابة العرض متكررة في SQL (zad_deal_fresh، لصفحة العروض zad_my_deals). لو قايمة اتغيرت هنا من غير مايجريشن، ده بيقع.
import { assertEquals } from "jsr:@std/assert@1";
import { OFFER_LINK_DOMAINS } from "../zad-brain/notificationOffers.ts";

const MIGRATIONS = new URL("../../migrations/", import.meta.url);

/** آخر مايجريشن فيها [marker] — هي اللي بتحكم على الإنتاج. */
async function latest(marker: string): Promise<string> {
  const names: string[] = [];
  for await (const e of Deno.readDir(MIGRATIONS)) if (e.name.endsWith(".sql")) names.push(e.name);
  for (const name of names.sort().reverse()) {
    const text = await Deno.readTextFile(new URL(name, MIGRATIONS));
    if (text.includes(marker)) return text.slice(text.indexOf(marker));
  }
  throw new Error(`no migration has: ${marker}`);
}

const quoted = (list: string) => [...list.matchAll(/["']([^"']+)["']/g)].map((m) => m[1]).sort();

const ts = await Deno.readTextFile(new URL("./dealFreshness.ts", import.meta.url));

Deno.test("SQL trusted domains match OFFER_LINK_DOMAINS + STORE_DOMAINS", async () => {
  const sql = await latest("create or replace function public.zad_deal_trusted_domains()");
  const store = ts.match(/const STORE_DOMAINS = \[([^\]]*)\]/)![1];
  assertEquals(quoted(sql.match(/select array\[([^\]]*)\]/)![1]), [...OFFER_LINK_DOMAINS, ...quoted(store)].sort());
});

Deno.test("SQL trusted source kinds match TRUSTED_KINDS", async () => {
  const sql = await latest("create or replace function public.zad_deal_fresh(");
  assertEquals(
    quoted(sql.match(/p_source_kind in \(([^)]*)\)/)![1]),
    quoted(ts.match(/const TRUSTED_KINDS = new Set\(\[([^\]]*)\]\)/)![1]),
  );
});
