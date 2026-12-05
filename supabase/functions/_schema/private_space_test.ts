// «حاجتي أنا» (بند ٩ + ٥٧): الصفوف متشفرة على الموبايل. مفيش فانكشن ولا ميجريشن تانية تقرا الجدول (توأم، عقل،
// ذكاء جماعة، تليجرام، تقارير)، ومفيش سياسة لغير صاحبه، ومتمسح ومتصدّر.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { policyStates } from "./policies_test.ts";

const ROOT = new URL("../../", import.meta.url);
const OWN = "20261224000000_private_space.sql";

async function* files(dir: URL, ext: string): AsyncGenerator<URL> {
  for await (const e of Deno.readDir(dir)) {
    const u = new URL(e.name + (e.isDirectory ? "/" : ""), dir);
    if (e.isDirectory) yield* files(u, ext);
    else if (e.name.endsWith(ext)) yield u;
  }
}

async function migrations(): Promise<Array<{ name: string; text: string }>> {
  const out: Array<{ name: string; text: string }> = [];
  for await (const f of files(new URL("migrations/", ROOT), ".sql")) {
    out.push({ name: f.pathname.split("/").pop()!, text: await Deno.readTextFile(f) });
  }
  return out.sort((a, b) => a.name.localeCompare(b.name));
}

Deno.test("no edge function and no other migration touches the private space", async () => {
  const offenders: string[] = [];
  for await (const f of files(new URL("functions/", ROOT), ".ts")) {
    const path = f.pathname.split("/functions/")[1];
    if (path.endsWith("_test.ts")) continue;
    if ((await Deno.readTextFile(f)).includes("zad_private_")) offenders.push(path);
  }
  for (const m of await migrations()) {
    if (m.name !== OWN && m.text.includes("zad_private_")) offenders.push(m.name);
  }
  assertEquals(offenders, []);
});

Deno.test("every policy on it is the owner's; it is exported and purged", async () => {
  const all = await migrations();
  const policies = [...policyStates(all).values()].filter((p) => p.table === "zad_private_rows");
  assertEquals(policies.map((p) => p.cmd).sort(), ["delete", "insert", "select", "update"]);
  const own = all.find((m) => m.name === OWN)!.text;
  for (const stmt of own.match(/create policy [^;]+;/g)!) {
    assert(stmt.includes("user_id = (select auth.uid())"), stmt);
    assert(!stmt.includes("family"), stmt);
  }
  assert(/user_id\s+uuid not null default auth\.uid\(\) references auth\.users\(id\) on delete cascade/.test(own));
  const text = all.map((m) => m.text).join("\n");
  const skipped = [...text.matchAll(/function public\.zad_export_my_data\(\)[\s\S]*?v_skip_tables constant text\[\] := array\[([\s\S]*?)\]/g)];
  assert(!skipped.at(-1)![1].includes("zad_private_rows"), "left out of the export");
});
