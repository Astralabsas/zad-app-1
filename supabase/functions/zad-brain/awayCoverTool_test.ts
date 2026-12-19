import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { AWAY_COVER_INTENT, execAwayCover } from "./awayCoverTool.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

type Row = Record<string, unknown>;
const FAM = "fam-away";
const MOM = "22222222-2222-4222-8222-222222222222";
const DAD = "11111111-1111-4111-8111-111111111111";
const KID = "44444444-4444-4444-8444-444444444444";
const NOW = new Date("2026-12-19T10:00:00Z");

function fakeSb() {
  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "fm-dad", family_id: FAM, is_home: true, user_id: DAD, role: "admin", alias: "بابا" },
      { id: "fm-mom", family_id: FAM, is_home: true, user_id: MOM, role: "member", alias: "ماما" },
      { id: "fm-sara", family_id: FAM, is_home: true, user_id: null, role: "member", alias: "سارة" },
      { id: "fm-kid", family_id: FAM, is_home: true, user_id: KID, role: "child", alias: "يوسف" },
    ],
    family_chores: [
      { id: "c1", family_id: FAM, assigned_to: "fm-mom", title: "غسيل المواعين", due_date: null, minutes: 20, is_completed: false },
      { id: "c2", family_id: FAM, assigned_to: "fm-mom", title: "كنس الصالة", due_date: "2026-12-20", minutes: 30, is_completed: false },
      { id: "c3", family_id: FAM, assigned_to: "fm-mom", title: "خلصت", due_date: null, minutes: 10, is_completed: true },
    ],
    family_chore_preferences: [{ member_id: "fm-dad", family_id: FAM, minutes_per_week: 0 }, { member_id: "fm-kid", family_id: FAM, minutes_per_week: 0 }, { member_id: "fm-sara", family_id: FAM, minutes_per_week: 60 }],
    agent_actions: [],
  };
  const rpcCalls: Array<{ name: string; args: Record<string, unknown> }> = [];
  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      let pending: Row[] | null = null;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (row: Row) => ((pending = [row]), (tables[table] ??= []).push(row), b);
      b.then = (ok: (v: unknown) => unknown) => {
        const m = pending ?? (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return Promise.resolve({ data: single ? m[0] ?? null : m, error: null }).then(ok);
      };
      return b;
    },
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      rpcCalls.push({ name, args });
      if (name === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === KID, error: null });
      if (name === "zad_away_cover_apply") return Promise.resolve({ data: { ok: true, moved: (args.p_moves as unknown[]).length }, error: null });
      if (name === "zad_away_cover_end") return Promise.resolve({ data: { ok: true, returned: 2 }, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  return { tables, rpcCalls, sb: sb as any };
}

async function withFlag<T>(on: boolean, f: () => Promise<T> | T): Promise<T> {
  const old = Deno.env.get("ZAD_AWAY_COVER");
  if (on) Deno.env.set("ZAD_AWAY_COVER", "1"); else Deno.env.delete("ZAD_AWAY_COVER");
  try { return await f(); } finally { if (old === undefined) Deno.env.delete("ZAD_AWAY_COVER"); else Deno.env.set("ZAD_AWAY_COVER", old); }
}

const input = (action: string) => ({ member: "ماما", until: "2026-12-25", action });

Deno.test("plan: who takes what, nothing written, asks for approval", async () => {
  await withFlag(true, async () => {
    const { sb, rpcCalls } = fakeSb();
    const out = await execAwayCover(sb, DAD, input("plan"), freshContext(DAD), undefined, NOW);
    assertStringIncludes(out, "سارة: غسيل المواعين، كنس الصالة");
    assertStringIncludes(out, "أطبّق التوزيع المؤقت ده؟");
    assert(!out.includes("خلصت"));
    assertEquals(rpcCalls.filter((c) => c.name === "zad_away_cover_apply").length, 0);
  });
});

Deno.test("plan: a helper without time leaves the chore uncovered", async () => {
  await withFlag(true, async () => {
    const { sb, tables } = fakeSb();
    tables.family_chore_preferences = [{ member_id: "fm-dad", family_id: FAM, minutes_per_week: 5 }, { member_id: "fm-kid", family_id: FAM, minutes_per_week: 5 }, { member_id: "fm-sara", family_id: FAM, minutes_per_week: 5 }];
    const out = await execAwayCover(sb, DAD, input("plan"), freshContext(DAD), undefined, NOW);
    assertStringIncludes(out, "مش هتتغطى");
  });
});

Deno.test("apply without explicit approval is refused", async () => {
  await withFlag(true, async () => {
    const { sb, rpcCalls } = fakeSb();
    for (const said of [undefined, "ماما تعبانه وزعوا", "لا"]) {
      const ctx = freshContext(DAD);
      ctx.said = said;
      const out = await execAwayCover(sb, DAD, input("apply"), ctx, undefined, NOW);
      assert(out.startsWith("مرفوض:"), String(said));
    }
    assertEquals(rpcCalls.filter((c) => c.name === "zad_away_cover_apply").length, 0);
  });
});

Deno.test("apply with approval calls the RPC with the planned moves", async () => {
  await withFlag(true, async () => {
    const { sb, rpcCalls, tables } = fakeSb();
    const ctx = freshContext(DAD);
    ctx.said = "اه";
    const out = await execAwayCover(sb, DAD, input("apply"), ctx, { source: "app_chat" }, NOW);
    assertStringIncludes(out, "اتوزعت 2 مهمة");
    const call = rpcCalls.find((c) => c.name === "zad_away_cover_apply")!;
    assertEquals(call.args.p_user, DAD);
    assertEquals(call.args.p_member, "fm-mom");
    assertEquals(call.args.p_until, "2026-12-25T00:00:00.000Z");
    const moves = call.args.p_moves as Array<{ chore_id: string; to_member: string }>;
    assertEquals(moves.map((m) => m.chore_id).sort(), ["c1", "c2"]);
    assert(moves.every((m) => m.to_member === "fm-sara"));
    assertEquals(ctx.mutationCount, 1);
    assertEquals(tables.agent_actions.length, 1);
  });
});

Deno.test("end returns the chores early; 'أنا' means the caller", async () => {
  await withFlag(true, async () => {
    const { sb, rpcCalls } = fakeSb();
    const out = await execAwayCover(sb, MOM, { member: "أنا", action: "end" }, freshContext(MOM), undefined, NOW);
    assertStringIncludes(out, "رجّعت 2 مهمة");
    assertEquals(rpcCalls.find((c) => c.name === "zad_away_cover_end")!.args.p_member, "fm-mom");
  });
});

Deno.test("flag off refuses and hides the tool; on offers it on the approval turn", async () => {
  const { sb } = fakeSb();
  await withFlag(false, async () => {
    assert((await execAwayCover(sb, DAD, input("plan"), freshContext(DAD), undefined, NOW)).startsWith("مرفوض:"));
    assertEquals(scopeToolsForSpecialist(CHAT_TOOLS, "family", null, ["cover_for_away"]).some((t) => t.name === "cover_for_away"), false);
    assertEquals(intentToolHints("ماما تعبانه مين يشيل شغلها").includes("cover_for_away"), false);
  });
  await withFlag(true, () => {
    assert(scopeToolsForSpecialist(CHAT_TOOLS, "family", null).some((t) => t.name === "cover_for_away"));
    assert(intentToolHints("ماما تعبانه مين يشيل شغلها").includes("cover_for_away"));
    assert(intentToolHints("هسافر اسبوع وزعوا مهامي").includes("cover_for_away"));
    assert(intentToolHints("رجعت رجعوا مهامي").includes("cover_for_away"));
    assertEquals(intentToolHints("اه").includes("cover_for_away"), false);
    assert(intentToolHints("اه", "توزيع مؤقت لمهام ماما...\nأطبّق التوزيع المؤقت ده؟").includes("cover_for_away"));
    assertEquals(AWAY_COVER_INTENT.test("اشتريت لبن"), false);
  });
});

Deno.test("a minor account is refused; validator and mutating registration", async () => {
  await withFlag(true, async () => {
    const { sb, rpcCalls } = fakeSb();
    const ctx = freshContext(KID);
    ctx.said = "اه";
    const out = await execAwayCover(sb, KID, { member: "أنا", until: "2026-12-25", action: "apply" }, ctx, undefined, NOW);
    assert(out.startsWith("مرفوض:"));
    assertEquals(rpcCalls.filter((c) => c.name.startsWith("zad_away")).length, 0);
  });
  assert(MUTATING_TOOLS.includes("cover_for_away"));
  const c = freshContext(DAD);
  assertEquals((await validateTool("cover_for_away", { member: "ماما", until: "غدا", action: "plan" }, {}, c)).ok, false);
  assertEquals((await validateTool("cover_for_away", { member: "ماما", until: "2026-12-25", action: "plan" }, {}, c)).ok, true);
});
