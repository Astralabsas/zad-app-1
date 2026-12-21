// حارس مسح الحساب (٢٠٢٦-١٢-٠٣): كل عمود بيشاور على شخص لازم يكون واحد من:
//   (١) مفتاح أجنبي `references auth.users … on delete cascade` في ميجريشن،
//   (٢) متعالج في آخر تعريف لـzad_purge_account_data (delete/update على الجدول بالعمود ده)،
//   (٣) متسجل تحت: CASCADE_ON_LIVE (متأكدين من pg_constraint) أو KEPT بسبب.
// وكل دلو تخزين لازم يتمسح (zad_purged_storage_objects) أو يتسجل بسبب.
// الأعمدة بتتجمع من schema.json (لقطة الحي) ومن `create table` / `add column` في المايجريشنز.

import { assert, assertEquals } from "jsr:@std/assert@1";

const DIR = new URL("../../migrations/", import.meta.url);

export const PERSON_COLUMN =
  /^(user_id|uid|[a-z_]*_user_id|owner_id|viewer_id|member_id|family_member_id|sender_id|inviter|invitee|assigned_to|reward_paid_to|[a-z_]*_by)$/;

/** اتقرا من pg_constraint على الحي (٢٠٢٦-١٢-٠٣): cascade على auth.users، أو على صف بيتمسح مع الحساب. */
const CASCADE_ON_LIVE: string[] = [
  "family_chore_preferences.member_id", // cascade مع family_members
  // member_id هنا فرد من بيت نفس الحساب، والصف عليه user_id بيتمسح cascade.
  "agent_goals.member_id",
  "zad_events.member_id",
  "zad_household_traits.member_id",
  "zad_item_preferences.member_id",
  "zad_learned_pending.member_id",
  "zad_member_facts.member_id",
  "zad_memory.member_id",
  "zad_household_twin.member_id", // الصف عليه user_id بيتمسح cascade
  "zad_purchase_ratings.member_id",
];

const KEPT: Record<string, string> = {
  "zad_agent_handoffs.approved_by": "set null: الطلب بتاع المرسل والمنفّذ، والموافق بيتشال اسمه بس",
  "zad_family_responsibilities.granted_by": "set null: المسؤولية بتاعة صاحبها، واللي إدّاهاله بيتشال اسمه بس",
  "zad_agent_handoffs.paid_by": "set null: الشرا متسجّل في دفتر صاحبه، والطلب بيفضل للمرسل والمنفّذ",
  "zad_agent_handoffs.for_user": "set null: المستفيد بيتشال اسمه بس، والطلب بيفضل للمرسل والمنفّذ",
  "family_chores.assigned_to": "مهامه بتتمسح بالـid (v_chores = assigned_to من صفوف عضويته)",
  "zad_bandit_shown.member_id": "الصف بيتمسح بـuser_id",
  "zad_bandit_state.member_id": "الصف بيتمسح بـuser_id",
  "zad_account_deletions.user_id": "إثبات إن الحساب طلب واتمسح",
  "zad_deletion_audit.owner_id": "سجل المسح (معرفات ومواعيد بس)؛ row_delete بيتمسح بعد ١٨٠ يوم",
  "price_index.user_id": "set null على الحي: سعر مجهول صاحبه",
  "zad_crowd_price_index.user_id": "view فوق price_index",
  "zad_my_staples.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_my_muted_staples.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_my_traits.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_my_muted_traits.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_my_all_traits.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_my_all_muted_traits.user_id": "view فوق zad_household_twin اللي بيتمسح cascade",
  "zad_away_cover.created_by": "صف مؤقت: بيتمسح عند الرجوع (٦٠ يوم بالكتير)، ومفيش سبب غياب فيه",
  "seasonal_events.created_by": "set null على الحي: مناسبة العيلة بتفضل",
  "sinking_funds.created_by": "set null على الحي: صندوق العيلة بيفضل",
  "zad_household_members.family_member_id": "رابط لعضوية العيلة: مسح العضوية بيمسح الاسم وسنة الميلاد (تريجر 20261231870000) وset null",
  "zad_household_members.linked_user_id": "set null على الحي: الفرد صف في بيت حساب تاني",
  "zad_persons.linked_user_id": "set null على auth.users؛ تريجر خروج العضو بيأرشف الشخص ويمسح اسمه وسنة ميلاده قبل كده",
  "zad_appointments.family_member_id": "set null مع family_members؛ الصف نفسه cascade مع صاحبه",
  "zad_pharmacy_items.family_member_id": "set null مع family_members؛ الصف نفسه cascade مع صاحبه",
  "zad_custody_schedules.proposed_by": "set null على auth.users؛ تريجر خروج العضو بيوقف الجدول الأول",
  "zad_custody_schedules.decided_by": "set null على auth.users؛ تريجر خروج العضو بيوقف الجدول الأول",
  "zad_custody_schedules.stopped_by": "set null على auth.users: تاريخ الجدول بيفضل للبيتين",
  "zad_custody_delegations.proposed_by": "set null على auth.users؛ تريجر خروج العضو بيوقف التفويض الأول",
  "zad_custody_delegations.decided_by": "set null على auth.users؛ تريجر خروج العضو بيوقف التفويض الأول",
  "zad_custody_delegations.stopped_by": "set null على auth.users: تاريخ التفويض بيفضل للبيتين",
  "zad_memory.superseded_by": "معرف ذكرى، مش شخص",
  "zad_glucose_alerts.acked_by": "set null على auth.users: النداء نفسه cascade مع صاحبه",
  "zad_family_wifi.set_by": "set null على auth.users: بصمة واي فاي بيت العيلة بتفضل للعيلة",
  "zad_customer_profile.updated_by": "مين كتب (موديل/عميل)، مش معرف",
  "zad_energy_ledger.settled_by": "function/cron، مش شخص",
};

const KEPT_BUCKETS: Record<string, string> = {
  "zad-flyers": "نشرات محلات بيرفعها أدمن زاد، مش ملفات عملا",
  "public-docs": "صفحات عامة (سياسة الخصوصية)",
};

export interface Column {
  table: string;
  column: string;
  cascades: boolean;
}

/** بيقسم جسم create table على الفواصل اللي بره الأقواس. */
function topLevelParts(body: string): string[] {
  const parts: string[] = [];
  let depth = 0, from = 0;
  for (let i = 0; i < body.length; i++) {
    if (body[i] === "(") depth++;
    else if (body[i] === ")") depth--;
    else if (body[i] === "," && depth === 0) {
      parts.push(body.slice(from, i));
      from = i + 1;
    }
  }
  parts.push(body.slice(from));
  return parts.map((p) => p.trim()).filter(Boolean);
}

const CASCADES = /references\s+(auth\.users|(public\.)?zad_users)\b[^,]*on\s+delete\s+cascade/i;

export function personColumns(sql: string): Column[] {
  const clean = sql.replace(/--[^\n]*/g, "").toLowerCase();
  const out: Column[] = [];
  const add = (table: string, def: string) => {
    const column = def.match(/^"?([a-z_][a-z0-9_]*)"?/)?.[1];
    if (column && PERSON_COLUMN.test(column)) out.push({ table, column, cascades: CASCADES.test(def) });
  };
  const create = /create\s+table\s+(?:if\s+not\s+exists\s+)?(?:public\.)?"?([a-z_][a-z0-9_]*)"?\s*\(/g;
  for (const m of clean.matchAll(create)) {
    let depth = 1, i = m.index + m[0].length;
    const start = i;
    for (; i < clean.length && depth > 0; i++) depth += clean[i] === "(" ? 1 : clean[i] === ")" ? -1 : 0;
    for (const part of topLevelParts(clean.slice(start, i - 1))) add(m[1], part);
  }
  for (const m of clean.matchAll(/alter\s+table\s+(?:if\s+exists\s+)?(?:only\s+)?(?:public\.)?([a-z_][a-z0-9_]*)\s+(add\s[^;]*);/g)) {
    for (const part of topLevelParts(m[2])) {
      const col = part.match(/^add\s+column\s+(?:if\s+not\s+exists\s+)?([\s\S]*)$/);
      if (col) add(m[1], col[1]);
    }
  }
  return out;
}

/** هل في جملة delete/update على الجدول ده بتذكر العمود. */
export function handledByPurge(body: string, table: string, column: string): boolean {
  const target = new RegExp(String.raw`\b(delete\s+from|update)\s+(public\.)?${table}\b`);
  return body.replace(/--[^\n]*/g, "").toLowerCase().split(";")
    .some((s) => target.test(s) && new RegExp(String.raw`\b${column}\b`).test(s));
}

async function migrations(): Promise<string[]> {
  const names: string[] = [];
  for await (const e of Deno.readDir(DIR)) if (e.name.endsWith(".sql")) names.push(e.name);
  return await Promise.all(names.sort().map((n) => Deno.readTextFile(new URL(n, DIR))));
}

function latestBody(files: string[], fn: string): string {
  const re = new RegExp(String.raw`create or replace function public\.${fn}\([\s\S]*?as (\$[a-z]*\$)([\s\S]*?)\1`, "gi");
  const all = files.flatMap((t) => [...t.matchAll(re)]);
  assert(all.length, `${fn} not found in migrations`);
  return all[all.length - 1][2];
}

/** كل عمود شخص (جدول.عمود) من اللقطة والمايجريشنز، ومعاه هل ميجريشن بتقول cascade. */
async function allColumns(files: string[]): Promise<Map<string, Column>> {
  const found = new Map<string, Column>();
  const put = (c: Column) => {
    const key = `${c.table}.${c.column}`;
    found.set(key, { ...c, cascades: c.cascades || (found.get(key)?.cascades ?? false) });
  };
  const snapshot = JSON.parse(await Deno.readTextFile(new URL("./schema.json", import.meta.url)));
  for (const [table, columns] of Object.entries(snapshot)) {
    if (table === "_meta" || table.startsWith("zad_view")) continue;
    for (const column of columns as string[]) {
      if (PERSON_COLUMN.test(column)) put({ table, column, cascades: false });
    }
  }
  for (const text of files) personColumns(text).forEach(put);
  return found;
}

async function unclassified(): Promise<string[]> {
  const files = await migrations();
  const body = latestBody(files, "zad_purge_account_data");
  return [...(await allColumns(files)).entries()]
    .filter(([key, c]) =>
      !c.cascades && !CASCADE_ON_LIVE.includes(key) && !(key in KEPT) && !handledByPurge(body, c.table, c.column)
    )
    .map(([key]) => key)
    .sort();
}

Deno.test("every column that points at a person cascades, is purged, or is kept with a reason", async () => {
  assertEquals(
    await unclassified(),
    [],
    "new person column: add `on delete cascade` to auth.users, handle it in zad_purge_account_data, or list it in KEPT with why",
  );
});

Deno.test("every storage bucket is purged or kept with a reason", async () => {
  const files = await migrations();
  const purged = latestBody(files, "zad_purged_storage_objects");
  const buckets = files.flatMap((t) =>
    [...t.matchAll(/insert\s+into\s+storage\.buckets[^;]*?values\s*\(\s*'([a-z0-9_-]+)'/gi)].map((m) => m[1])
  );
  assert(buckets.includes("family-chat"));
  assertEquals(
    [...new Set(buckets)].filter((b) => !purged.includes(`'${b}'`) && !(b in KEPT_BUCKETS)),
    [],
    "new bucket: add it to zad_purged_storage_objects or to KEPT_BUCKETS",
  );
});

Deno.test("the guard sees a new uncovered table", () => {
  const cols = personColumns(`
    create table public.zad_new (id uuid primary key, user_id uuid not null, kind text check (kind in ('a','b')));
    create table zad_ok (user_id uuid references auth.users(id) on delete cascade);
    alter table public.zad_x add column if not exists approved_by uuid;
  `);
  assertEquals(cols, [
    { table: "zad_new", column: "user_id", cascades: false },
    { table: "zad_ok", column: "user_id", cascades: true },
    { table: "zad_x", column: "approved_by", cascades: false },
  ]);
  assert(!handledByPurge("delete from zad_new_other where user_id = p;", "zad_new", "user_id"));
  assert(handledByPurge("delete from zad_new where user_id = p;", "zad_new", "user_id"));
});
