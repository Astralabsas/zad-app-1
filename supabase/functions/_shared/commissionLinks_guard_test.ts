import { assertEquals } from "jsr:@std/assert@1";
import { commissionAmazonUrl } from "./commissionLinks.ts";

const FUNCTIONS_DIR = new URL("../", import.meta.url);
const ALLOWED = new Set(["commissionLinks.ts", "amazonMarket.ts", "localStores.ts"]);
const SHOP_URL = /https:\/\/(www\.)?amazon\.[a-z.]+\/(s\?|dp\/|gp\/)/;

function isNonTestTs(path: string): boolean {
  return path.endsWith(".ts") && !path.endsWith(".test.ts") && !path.endsWith("_test.ts");
}

async function walk(dir: URL): Promise<URL[]> {
  const out: URL[] = [];
  for await (const entry of Deno.readDir(dir)) {
    const child = new URL(entry.isDirectory ? `${entry.name}/` : entry.name, dir);
    if (entry.isDirectory) out.push(...await walk(child));
    else if (isNonTestTs(entry.name)) out.push(child);
  }
  return out;
}

Deno.test("no amazon shopping URL is built outside commissionLinks.ts and amazonMarket.ts", async () => {
  const offenders: string[] = [];
  for (const file of await walk(FUNCTIONS_DIR)) {
    const name = file.pathname.split("/").pop() ?? "";
    if (ALLOWED.has(name) && file.pathname.includes("/_shared/")) continue;
    const lines = (await Deno.readTextFile(file)).split("\n");
    lines.forEach((line, i) => {
      if (/^\s*(\/\/|\*|\/\*)/.test(line)) return; // تعليق
      if (SHOP_URL.test(line)) offenders.push(`${file.pathname}:${i + 1}`);
    });
  }
  assertEquals(offenders, [], `amazon shopping URL built outside the allowed files:\n${offenders.join("\n")}`);
});

const OTHER_TAG_EG = "https://www.amazon.eg/dp/B0ABCDEFGH?tag=someone-else-21";
const OTHER_TAG_SA = "https://www.amazon.sa/dp/B0ABCDEFGH?tag=someone-else-20";
const fakeEnv = (name: string) =>
  ({
    AMAZON_ASSOCIATE_TAG_EG: "zad-eg-21",
    AMAZON_ASSOCIATE_TAG_SA: "zad-sa-20",
  })[name];

Deno.test("EG product URL with someone else's tag comes out with our EG tag", () => {
  const out = commissionAmazonUrl(OTHER_TAG_EG, { country: "EG", env: fakeEnv });
  assertEquals(out !== null, true);
  assertEquals(new URL(out!).searchParams.get("tag"), "zad-eg-21");
});

Deno.test("SA product URL with someone else's tag comes out with our SA tag", () => {
  const out = commissionAmazonUrl(OTHER_TAG_SA, { country: "SA", env: fakeEnv });
  assertEquals(out !== null, true);
  assertEquals(new URL(out!).searchParams.get("tag"), "zad-sa-20");
});
