// الباب الوحيد للروابط (SMART_AFFILIATE_PLAN): مفيش ملف بيبني رابط `amazon.*` أو `shein` بإيده. كل رابط خارج بيعدّي على
// _shared/commissionLinks.ts. التست بيقرا كل ملفات .ts (غير التستات) تحت supabase/functions ويفشل لو لقى سطر (مش تعليق)
// فيه رابط https لدومين أمازون/SHEIN، أو اسم هوست أمازون مكتوب لوحده، برا الملفات المسموحة. كل استثناء ليه سبب.
import { assertEquals } from "jsr:@std/assert@1";

const ROOT = new URL("../", import.meta.url);
// المجلدات/الملفات اللي هي الباب نفسه أو جزء منه.
const DOOR = ["_shared/commissionLinks.ts", "shein-link-converter/", "amazon-creators-search/"];
// استثناءات مسمّاة، كل واحد بسببه.
const ALLOWED: Record<string, string> = {
  "_shared/amazonMarket.ts": "بانيّ الدومين والتاج الأساسي (searchUrl/productUrl) اللي commissionLinks نفسه بيستعمله",
  "zad-brain/notificationOffers.ts": "قايمة دومينات للمطابقة بس، مش بتبني رابط",
  "_shared/localStores.ts": "بحث متاجر محلية (تركيا والإمارات…) من غير تاج ولا أي باراميتر عمولة (مالناش تاج هناك)",
};

const LINK = /https?:\/\/[^\s"'`]*(?:amazon\.|shein)/i;
const HOST = /["'`](?:www\.)?amazon\.(?:com?\.)?[a-z]{2,3}["'`]/i;
const isComment = (l: string) => /^\s*(?:\/\/|\/?\*)/.test(l);

export function offendersIn(text: string): number[] {
  const hits: number[] = [];
  text.split("\n").forEach((l, i) => {
    if (!isComment(l) && (LINK.test(l) || HOST.test(l))) hits.push(i + 1);
  });
  return hits;
}

async function* tsFiles(dir: URL, rel = ""): AsyncGenerator<string> {
  for await (const e of Deno.readDir(dir)) {
    if (e.isDirectory) yield* tsFiles(new URL(`${e.name}/`, dir), `${rel}${e.name}/`);
    else if (e.name.endsWith(".ts") && !e.name.endsWith("_test.ts")) yield `${rel}${e.name}`;
  }
}

export async function bypassers(extraFiles: Record<string, string> = {}): Promise<string[]> {
  const bad: string[] = [];
  const check = (rel: string, text: string) => {
    if (DOOR.some((d) => rel === d || (d.endsWith("/") && rel.startsWith(d))) || rel in ALLOWED) return;
    if (offendersIn(text).length) bad.push(rel);
  };
  for await (const rel of tsFiles(ROOT)) check(rel, await Deno.readTextFile(new URL(rel, ROOT)));
  for (const [rel, text] of Object.entries(extraFiles)) check(rel, text);
  return bad.sort();
}

Deno.test("no file outside the door builds an amazon or shein link by hand", async () => {
  assertEquals(await bypassers(), []);
});

Deno.test("mutation: a new file that builds an amazon or shein URL is caught", async () => {
  const bad = await bypassers({
    "zad-new/x.ts": "const u = `https://www.amazon.sa/s?k=${q}&tag=mine`;",
    "zad-new/y.ts": 'const u = "https://shein.com/search?q=" + q;',
    "zad-new/z.ts": 'const host = "www.amazon.eg";',
    "zad-new/ok.ts": "// https://www.amazon.sa/x in a comment is fine\nconst a = 1;",
  });
  assertEquals(bad, ["zad-new/x.ts", "zad-new/y.ts", "zad-new/z.ts"]);
});
