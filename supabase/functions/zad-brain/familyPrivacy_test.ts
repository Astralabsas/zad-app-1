// خصوصية البيت: أرقام أي فرد تاني مابتوصلش للقطة ولا لأي أداة بتقرا العيلة، من غير أي env flag.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildFamilySnapshot } from "./snapshotFamily.ts";
import { execHouseholdLookups } from "./execHouseholdLookups.ts";
import { isChildSnapshot } from "./validators.ts";
import { childToneBlock } from "./persona.ts";

type Row = Record<string, unknown>;

const members: Row[] = [
  { id: "m1", family_id: "f", user_id: "me", role: "admin", alias: "أحمد", balance: 111, savings_goal: 222 },
  { id: "m2", family_id: "f", user_id: "other", role: "child", alias: "سارة", balance: 9999, savings_goal: 7777 },
];
const tables: Record<string, Row[]> = {
  family_members: members,
  family_tasbiha: [
    { family_id: "f", user_id: "me", tree_name: "شجرتي" },
    { family_id: "f", user_id: "other", tree_name: "شجرة_سارة" },
  ],
  family_chores: [{ family_id: "f", title: "غسيل", reward_amount: 5, is_completed: false }],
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
  for (const leak of ["9999", "7777", "شجرة_سارة"]) assert(!json.includes(leak), leak);
  assertEquals(family!.members.map((m) => Object.keys(m).sort()), [["alias", "online_now", "role"], ["alias", "online_now", "role"]]);
  assertEquals(family!.mine, { role: "admin", alias: "أحمد", balance: 111, savings_goal: 222 });
  assertEquals(family!.tasbiha.map((t) => t.name), ["شجرتي"]);
  assertEquals(family!.chores.length, 1);
  assertEquals(family!.goals.length, 1);
});

Deno.test("snapshot: a child account is still recognised and still hears its own goal", async () => {
  const { family } = await snapshotFor("child");
  assert(isChildSnapshot({ family }));
  assertEquals(family!.mine.savings_goal, 222);
  assert(childToneBlock({ family }) !== "");
});

Deno.test("query_family: the customer's own balance only", async () => {
  // deno-lint-ignore no-explicit-any
  const reply = await execHouseholdLookups("query_family", fakeSb(), "me", {}, {}, {} as any, {} as any, {} as any);
  assertStringIncludes(reply!, "111");
  assertStringIncludes(reply!, "سارة");
  assert(!reply!.includes("9999") && !reply!.includes("7777"), reply);
});

Deno.test("no flag left that could open other members' figures", async () => {
  for (const file of ["./index.ts", "./snapshotFamily.ts"]) {
    assert(!(await Deno.readTextFile(new URL(file, import.meta.url))).includes("ZAD_FAMILY_PERSONA"), file);
  }
});
