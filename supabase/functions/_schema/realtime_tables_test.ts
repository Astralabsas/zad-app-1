// The app hears all its tables on one Realtime channel, so one table missing from supabase_realtime silences every one.
import { assertEquals } from "jsr:@std/assert@1";

const root = new URL("../../../", import.meta.url);

Deno.test("every table live_sync.dart listens to is added to supabase_realtime by a migration", async () => {
  const dart = await Deno.readTextFile(new URL("zad_flutter/lib/shared/sync/live_sync.dart", root));
  const block = (name: string) => dart.match(new RegExp(`${name} = <[^>]*>\\{([\\s\\S]*?)\\n\\};`))![1];
  const tables = new Set([
    ...[...block("kLiveTables").matchAll(/'(\w+)':/g)].map((m) => m[1]),
    ...[...block("kHouseholdTables").matchAll(/'(\w+)'/g)].map((m) => m[1]),
  ]);
  assertEquals(tables.size > 15, true);

  const published = new Set<string>();
  const dir = new URL("supabase/migrations/", root);
  for await (const f of Deno.readDir(dir)) {
    const sql = (await Deno.readTextFile(new URL(f.name, dir))).replace(/--.*$/gm, "");
    if (!/alter publication supabase_realtime add table/i.test(sql)) continue;
    for (const m of sql.matchAll(/add table (?:public\.)?(\w+)/gi)) published.add(m[1]);
    for (const list of sql.matchAll(/array\s*\[([^\]]*)\]/gi)) {
      for (const m of list[1].matchAll(/'(\w+)'/g)) published.add(m[1]);
    }
  }
  assertEquals([...tables].filter((t) => !published.has(t)), []);
});
