// بند ٥٠: بيانات السكر والأنسولين والحالة الصحية مابتدخلش برومبت ولا توأم ولا ذكاء جماعة ولا تليجرام، وبتتمسح وبتتصدّر.
import { assert, assertEquals } from "jsr:@std/assert@1";

const ROOT = new URL("../../", import.meta.url);
const TABLES = [
  "zad_glucose_settings", "zad_glucose_viewers", "zad_glucose_readings", "zad_insulin_regimens",
  "zad_insulin_doses", "zad_glucose_meals", "zad_health_context",
];
const HEALTH = /zad_(glucose|insulin)_[a-z_]+|zad_health_context/;
/**
 * الوحيدين اللي مسموح لهم يلمسوا الداتا دي من السيرفر. ٧٫٤: الشيف بيقرا الحالة المعلنة للمدفوع بس.
 * ٨/١٢ (قرار المالك): علامة قايمة الشرا لصاحب الحساسية بس، من غير موديل (التست تحت بيقيّد مين يناديها).
 * ١٣/١٢ (٢.٨): كارت الطوارئ بيقرا صفوف العميل نفسه وصفوف الأفراد اللي وافقوا على مشاركة «الأدوية» بس
 * (zad_family_share_granted)، من غير موديل ولا برومبت.
 */
const ALLOWED_TS = [
  "zad-core-intelligence/healthContext.ts",
  "zad-brain/shoppingHealthAllergy.ts",
  // 2.10 (13/12، قرار المالك): متابعة الحالات المزمنة للشخص نفسه، خلف ZAD_CARE_PLANS.
  "zad-brain/careContext.ts",
  "zad-brain/emergencyCardData.ts",
];

async function* files(dir: URL, ext: string): AsyncGenerator<URL> {
  for await (const e of Deno.readDir(dir)) {
    const u = new URL(e.name + (e.isDirectory ? "/" : ""), dir);
    if (e.isDirectory) yield* files(u, ext);
    else if (e.name.endsWith(ext)) yield u;
  }
}

Deno.test("no edge function reads the health tables, except the paid-only context reader", async () => {
  const offenders: string[] = [];
  for await (const f of files(new URL("functions/", ROOT), ".ts")) {
    const path = f.pathname.split("/functions/")[1];
    if (path.endsWith("_test.ts") || ALLOWED_TS.includes(path)) continue;
    // فحص «لسه ينفع يتبعت؟» بيرجع true/false بس، من غير أي داتا صحية.
    const code = (await Deno.readTextFile(f)).replaceAll("zad_glucose_still_relevant", "");
    if (HEALTH.test(code)) offenders.push(path);
  }
  assertEquals(offenders, []);
});

Deno.test("the shopping badge reader is reachable only from its own action, on the caller's own token", async () => {
  const importers: string[] = [];
  for await (const f of files(new URL("functions/", ROOT), ".ts")) {
    const path = f.pathname.split("/functions/")[1];
    if (path.endsWith("_test.ts") || path === "zad-brain/shoppingHealthAllergy.ts") continue;
    if ((await Deno.readTextFile(f)).includes("shoppingHealthAllergy.ts\"")) importers.push(path);
  }
  assertEquals(importers, ["zad-brain/index.ts"]);
  const index = await Deno.readTextFile(new URL("functions/zad-brain/index.ts", ROOT));
  const calls = [...index.matchAll(/loadOwnShoppingAllergens\(/g)];
  assertEquals(calls.length, 1);
  const action = index.indexOf('body.action === "shopping_allergy_flags"');
  assert(action > 0 && calls[0].index! > action && calls[0].index! - action < 900, "called outside the badge action");
  assert(/ownRequest: !hasServiceRoleAuthorization\(req, SERVICE_ROLE_KEY\)/.test(index), "not limited to the user's own token");
});

Deno.test("no other migration reads the health tables (twin, crowd, family brain)", async () => {
  const offenders: string[] = [];
  for await (const f of files(new URL("migrations/", ROOT), ".sql")) {
    const name = f.pathname.split("/").pop()!;
    if (name.startsWith("20261215") || name === "20261231996000_chronic_care.sql") continue;
    if (HEALTH.test(await Deno.readTextFile(f))) offenders.push(name);
  }
  assertEquals(offenders, []);
});

Deno.test("every health table is exported (user_id, not skipped) and purged (cascade on auth.users)", async () => {
  const sql: string[] = [];
  const all: string[] = [];
  for await (const f of files(new URL("migrations/", ROOT), ".sql")) all.push(f.pathname);
  for (const p of all.sort()) sql.push(await Deno.readTextFile(p));
  const text = sql.join("\n");
  const exports = [...text.matchAll(/function public\.zad_export_my_data\(\)[\s\S]*?v_skip_tables constant text\[\] := array\[([\s\S]*?)\]/g)];
  const skipped = exports.at(-1)![1];
  for (const t of TABLES) {
    const create = new RegExp(`create table if not exists public\\.${t} \\(([\\s\\S]*?)\\n\\);`).exec(text);
    assert(create, `${t} not created`);
    assert(/\n\s*user_id\s+uuid[^\n]*references auth\.users\(id\) on delete cascade/.test("\n" + create[1]), `${t}: user_id cascade`);
    assert(!skipped.includes(`'${t}'`), `${t} left out of the export`);
  }
});
