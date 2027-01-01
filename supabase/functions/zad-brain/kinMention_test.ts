import { assert, assertEquals } from "jsr:@std/assert@1";
import { familyKinTurn, kinMention } from "./kinMention.ts";
import { buildFamilySnapshot } from "./snapshotFamily.ts";
import { intentToolHints } from "./specialists.ts";

type Row = Record<string, unknown>;

/** عيلة وهمية: «me» و«موني» (لقب في الملف) من غير أي صلة محفوظة. */
function fake(extra: Record<string, Row[]> = {}) {
  const saved: Row[] = [];
  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "m-me", family_id: "f", user_id: "me", alias: "سامر", role: "admin" },
      { id: "m-2", family_id: "f", user_id: "u2", alias: "موني", role: "member" },
    ],
    ...extra,
  };
  const from = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let single = false;
    const b: Record<string, unknown> = {};
    for (const m of ["select", "order", "limit", "gte", "is", "or"]) b[m] = () => b;
    b.eq = (c: string, v: unknown) => (filters.push((r) => !(c in r) || r[c] === v), b);
    b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
    b.in = (c: string, vs: unknown[]) => (filters.push((r) => !(c in r) || vs.includes(r[c])), b);
    b.maybeSingle = () => (single = true, b);
    b.upsert = (row: Row) => (saved.push(row), Promise.resolve({ error: null }));
    b.then = (ok: (v: unknown) => unknown) => {
      const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
      return ok({ data: single ? hit[0] ?? null : hit, error: null });
    };
    return b;
  };
  const rpc = (name: string) =>
    Promise.resolve({ data: name === "zad_family_partners" ? [{ user_id: "u2", alias: "موني" }] : [], error: null });
  // deno-lint-ignore no-explicit-any
  return { sb: { from, rpc } as any, saved };
}

const turn = (message: string, mayWrite = true) => ({ message, asked: "", mayWrite });
const MONI = [{ userId: "u2", name: "موني" }];

Deno.test("the production messages: «لماما موني» saves the relation and offers the tool", async () => {
  const w = fake();
  const r = await familyKinTurn(w.sb, "me", turn("الدوا ال ايزي كارد لماما موني"));
  assertEquals(w.saved.map((s) => [s.member_id, s.relation]), [["u2", "mother"]]);
  assertEquals(r.tools, ["set_family_relation"]);
});

Deno.test("either order, with the prefixes", () => {
  for (const [msg, relation] of [
    ["ماما موني", "mother"], ["موني ماما", "mother"], ["دوا بتاع ماما موني", "mother"], ["عند ماما موني", "mother"],
    ["اخويا موني", "brother"], ["لأخويا موني", "brother"], ["لـماما لموني", "mother"],
  ]) {
    const found = kinMention(msg, MONI);
    assertEquals(found?.kind === "save" ? found.relation : null, relation, msg);
  }
});

Deno.test("«لماما» without a name asks to confirm, never saves", async () => {
  const w = fake();
  const r = await familyKinTurn(w.sb, "me", turn("لماما بيتاخد مرة قبل النوم"));
  assertEquals(w.saved, []);
  assert(r.block.includes("ماما") && r.block.includes("موني") && r.block.includes("يأكد"), r.block);
});

Deno.test("no save: an unknown name, a message to the member, no write allowed, a relation already saved", async () => {
  const two = [...MONI, { userId: "u3", name: "تيم" }];
  assertEquals(kinMention("الدوا لماما سعاد", two), null);
  assert(kinMention("قول لموني ماما جاية", two)?.kind !== "save");
  assertEquals(kinMention("لماما موني", [{ userId: "u2", name: "موني", relation: "sister" }]), null);
  const w = fake();
  await familyKinTurn(w.sb, "me", turn("لماما موني", false));
  assertEquals(w.saved, []);
});

Deno.test("the snapshot marks a member with no saved relation", async () => {
  const build = async (rels: Row[]) =>
    (await buildFamilySnapshot(fake({ zad_member_relations: rels }).sb, "me", {
      data: { family_id: "f", role: "admin", alias: "سامر" },
    }, [], {})).family!.members.map((m) => m.relation_unknown ?? false);
  assertEquals(await build([]), [false, true]);
  assertEquals(await build([{ owner_id: "me", member_id: "u2", relation: "mother" }]), [false, false]);
});

Deno.test("«موني ماما» alone is still the old offer rule", () => {
  assert(intentToolHints("موني ماما").includes("set_family_relation"));
});
