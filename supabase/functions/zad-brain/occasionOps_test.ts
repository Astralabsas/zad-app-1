import { assert, assertEquals } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { proposeOccasionOps, type OpsPort } from "./occasionOps.ts";

const mk = (userId: string, alias: string, role: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${userId}`, alias, role, chatId: null, familyId: "fam", ...extra });
const me = mk("u-me", "انا", "admin");
const dad = mk("u-dad", "بابا", "member");
const mom = mk("u-mom", "ماما", "member");
const kid = mk("u-kid", "يوسف", "child", { childMode: true });

function port(holds: OpsPort["holds"]) {
  const rows: AgentHandoffRecord[] = [];
  const p: OpsPort = {
    household: async () => ({ sender: { ...me, familyId: "fam" }, members: [dad, mom, kid] }),
    insert: async (r) => { rows.push(r); return null; },
    holds,
  };
  return { p, rows };
}
const NOW = Date.parse("2026-12-19T10:00:00Z");
async function withMesh<T>(run: () => Promise<T>) {
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try { return await run(); } finally { Deno.env.delete("ZAD_FAMILY_MESH"); }
}

Deno.test("eid: 3 tasks, child owns none, each owner gets a pending errand, no self-approval", () => withMesh(async () => {
  const { p, rows } = port(async () => [
    { user_id: "u-dad", domain: "house_money" }, { user_id: "u-mom", domain: "groceries" }, { user_id: "u-kid", domain: "groceries" },
  ]);
  const out = await proposeOccasionOps("eid", "u-me", p, NOW);
  assert(out?.includes("مفيش حاجة اتنفّذت"), String(out));
  assertEquals(out!.split("\n").filter((l) => l.startsWith("- ")).length, 3);
  assertEquals(rows.length, 3);
  assertEquals(rows.map((r) => r.to_user_id).sort(), ["u-dad", "u-mom", "u-mom"]);
  for (const r of rows) {
    assertEquals(r.status, "pending");
    assertEquals(r.handoff_kind, "errand");
    assert(r.to_user_id !== r.from_user_id && r.to_user_id !== "u-kid");
  }
}));

Deno.test("the sender's own task is never a proposal to themselves", () => withMesh(async () => {
  const { p, rows } = port(async () => [{ user_id: "u-me", domain: "groceries" }]);
  const out = await proposeOccasionOps("eid", "u-me", p, NOW);
  assert(out?.includes("عليك انت"));
  assertEquals(rows.length, 0);
}));

Deno.test("a failed read degrades to null (plain plan text only)", async () => {
  const { p, rows } = port(async () => { throw new Error("db"); });
  assertEquals(await proposeOccasionOps("eid", "u-me", p, NOW), null);
  assertEquals(rows.length, 0);
});
