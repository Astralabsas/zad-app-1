// خصوصية البيت: أرقام أي فرد تاني مابتوصلش للقطة ولا لأي أداة بتقرا العيلة، من غير أي env flag.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildFamilySnapshot } from "./snapshotFamily.ts";
import { execHouseholdLookups } from "./execHouseholdLookups.ts";
import { isChildSnapshot } from "./validators.ts";
import { childToneBlock } from "./persona.ts";

type Row = Record<string, unknown>;

const members: Row[] = [
  { id: "m1", family_id: "f", is_home: true, user_id: "me", role: "admin", alias: "أحمد", balance: 111, savings_goal: 222 },
  { id: "m2", family_id: "f", is_home: true, user_id: "other", role: "child", alias: "سارة", balance: 9999, savings_goal: 7777 },
  { id: "m3", family_id: "f", is_home: true, user_id: "adult", role: "member", alias: "منى", balance: 5555, savings_goal: 0 },
  { id: "m4", family_id: "f", is_home: true, user_id: "kid2", role: "child", alias: "عمر", balance: 333, savings_goal: 0 },
];
const tables: Record<string, Row[]> = {
  family_members: members,
  family_tasbiha: [
    { family_id: "f", user_id: "me", tree_name: "شجرتي" },
    { family_id: "f", user_id: "other", tree_name: "شجرة_سارة" },
  ],
  family_chores: [
    { family_id: "f", assigned_to: "m1", title: "غسيل", reward_amount: 5, is_completed: false },
    { family_id: "f", assigned_to: "m2", title: "مهمة_سارة", reward_amount: 40, is_completed: false },
  ],
  family_goals: [{ family_id: "f", target_amount: 1000, current_amount: 200, month_year: "2026-12" }],
};

// fake بيحترم eq وبيرجّع الأعمدة المطلوبة في select بس، زي PostgREST.
function fakeSb() {
  const query = (table: string) => {
    let rows = tables[table] ?? [];
    let cols: string[] = [];
    const run = () => rows.map((r) => Object.fromEntries(cols.map((c) => [c, r[c]])));
    const q: Record<string, unknown> = {
      select: (s: string) => (cols = s.split(","), q),
      eq: (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), q),
      in: (c: string, v: unknown[]) => (rows = rows.filter((r) => v.includes(r[c])), q),
      maybeSingle: () => Promise.resolve({ data: run()[0] ?? null, error: null }),
      then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: run(), error: null }).then(ok),
    };
    for (const m of ["neq", "is", "or", "order", "limit", "gte"]) q[m] = () => q;
    return q;
  };
  // deno-lint-ignore no-explicit-any
  return { from: query, rpc: () => Promise.resolve({ data: null, error: null }) } as any;
}

const snapshotFor = (role: string) =>
  buildFamilySnapshot(fakeSb(), "me", { data: { family_id: "f", role, alias: "أحمد", balance: 111, savings_goal: 222 } }, [], {});

Deno.test("snapshot: no other member's figures or tasbiha, no env flag; own and household rows stay", async () => {
  const { family } = await snapshotFor("admin");
  const json = JSON.stringify(family);
  for (const leak of ["9999", "7777", "5555", "333", "شجرة_سارة"]) assert(!json.includes(leak), leak);
  assertEquals(family!.members.length, 4);
  for (const m of family!.members) {
    // relation_unknown is about the viewer's own saved relations, never the other member's data.
    const { relation_unknown: _, ...keys } = m;
    assertEquals(Object.keys(keys).sort(), ["alias", "member_id", "online_now", "role", "user_id"]);
  }
  assertEquals(family!.mine, { role: "admin", alias: "أحمد", balance: 111, savings_goal: 222 });
  assertEquals(family!.tasbiha.map((t) => t.name), ["شجرتي"]);
  assertEquals(family!.chores.length, 2);
  assertEquals(family!.goals.length, 1);
});

Deno.test("snapshot: a child account is still recognised and still hears its own goal", async () => {
  const { family } = await snapshotFor("child");
  assert(isChildSnapshot({ family }));
  assertEquals(family!.mine.savings_goal, 222);
  assert(childToneBlock({ family }) !== "");
});

Deno.test("snapshot: a child gets only its own chores and no family money goals", async () => {
  const { family } = await buildFamilySnapshot(
    fakeSb(), "other", { data: { family_id: "f", role: "child", alias: "سارة", balance: 9999, savings_goal: 7777 } }, [], {},
  );
  assertEquals(family!.chores.map((c) => c.title), ["مهمة_سارة"]);
  assertEquals(family!.goals, []);
});

// الأعمدة المطلوبة بس، والفلتر على العضوية بيرجّع صف السائل.
async function queryFamily(me: string) {
  // deno-lint-ignore no-explicit-any
  return (await execHouseholdLookups("query_family", fakeSb(), me, {}, {}, {} as any, {} as any, {} as any))!;
}

Deno.test("query_family: a parent sees own and the children's balances, never another adult's", async () => {
  const reply = await queryFamily("me");
  assertStringIncludes(reply, "111");
  assertStringIncludes(reply, "9999");
  assert(!reply.includes("5555") && !reply.includes("7777"), reply);
});

Deno.test("query_family: a child and a non-admin adult see their own only", async () => {
  const child = await queryFamily("other");
  assertStringIncludes(child, "9999");
  assert(!child.includes("111") && !child.includes("5555") && !child.includes("333"), child);
  const adult = await queryFamily("adult");
  assertStringIncludes(adult, "5555");
  assert(!adult.includes("111") && !adult.includes("9999") && !adult.includes("333"), adult);
});

Deno.test("no flag left that could open other members' figures", async () => {
  for (const file of ["./index.ts", "./snapshotFamily.ts"]) {
    assert(!(await Deno.readTextFile(new URL(file, import.meta.url))).includes("ZAD_FAMILY_PERSONA"), file);
  }
});

// 9.2: حد موافقة المسؤولين الاتنين بيوصل للكبار بس، ومن غير قيمة أو مع فشل القراءة المفتاح يغيب والباقي سليم.
async function twoOk(role: string, rows: Row[] | "error", who = "me") {
  const prev = tables.family_groups;
  tables.family_groups = rows === "error" ? [] : rows;
  const sb = fakeSb();
  if (rows === "error") {
    const from = sb.from;
    sb.from = (t: string) => {
      if (t !== "family_groups") return from(t);
      const q: Record<string, unknown> = { maybeSingle: () => Promise.reject(new Error("boom")) };
      q.select = q.eq = () => q;
      return q;
    };
  }
  try {
    return (await buildFamilySnapshot(sb, who, { data: { family_id: "f", role, alias: "أحمد", balance: 1, savings_goal: 0 } }, [], {})).family!;
  } finally {
    if (prev) tables.family_groups = prev; else delete tables.family_groups;
  }
}

Deno.test("snapshot: an adult gets two_ok_above when the house rule is set", async () => {
  const f = await twoOk("admin", [{ id: "f", two_ok_above: "500" }]);
  assertEquals((f as Record<string, unknown>).two_ok_above, 500);
});

Deno.test("snapshot: two_ok_above is left out when the rule is off", async () => {
  const f = await twoOk("admin", [{ id: "f", two_ok_above: null }]);
  assert(!("two_ok_above" in f));
});

Deno.test("snapshot: a child never gets two_ok_above", async () => {
  const f = await twoOk("child", [{ id: "f", two_ok_above: 500 }], "other");
  assert(!("two_ok_above" in f));
});

Deno.test("snapshot: a failed family_groups read leaves the rest of the snapshot intact", async () => {
  const f = await twoOk("admin", "error");
  assert(!("two_ok_above" in f));
  assertEquals(f.members.length, 4);
  assertEquals(f.chores.length, 2);
});
