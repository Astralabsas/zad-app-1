// 8.5 — message_coparent: الطفل المشترك بس، والتوصيل للوالد التاني لوحده.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { type CoParentKid, type CoParentPort, coparentTextProblem, execMessageCoparent } from "./execCoParent.ts";
import { deliverDueHandoffs, type DueHandoff, type HandoffDeliveryPort } from "./execMemberHandoff.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

const NOW = Date.parse("2026-12-19T10:00:00Z");
const mk = (userId: string, alias: string, role: string, familyId: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${userId}`, alias, role, chatId: null, familyId, ...extra });
const mama = mk("u-mama", "ماما", "admin", "famA");
const baba = mk("u-baba", "بابا", "admin", "famB");
const baba2 = mk("u-baba2", "عمو", "admin", "famB");
const yousef: CoParentKid = { personId: "p-yousef", name: "يوسف", parents: [baba] };
const salma: CoParentKid = { personId: "p-salma", name: "سلمى", parents: [baba] };
const approve = "ايوه ابعتها";

function port(o: { sender?: MeshMember | null; kids?: CoParentKid[]; linked?: boolean; insertErr?: string | null } = {}) {
  const rows: AgentHandoffRecord[] = [];
  const asked: string[] = [];
  const p: CoParentPort = {
    coparentHome: async () => o.sender === null ? null : { sender: o.sender ?? mama, kids: o.kids ?? [yousef] },
    areCoparents: async (_f, _from, to) => { asked.push(to); return o.linked !== false; },
    insert: async (r) => { rows.push(r); return o.insertErr ?? null; },
  };
  return { p, rows, asked };
}
async function withMesh<T>(value: string, run: () => Promise<T> | T): Promise<T> {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", value);
  try { return await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
}
const base = { child: "يوسف", domain: "child_school", text: "يوسف عنده امتحان الأحد، رجّعه بدري" };

Deno.test("ordinary child messages are not mistaken for money or court", () => {
  for (const t of ["يوسف هيقضي اليوم عندك الجمعة", "عليه واجب الحساب بكرة", "هوصله حول الساعة ٥", "عنده امتحان الدين الأحد"]) {
    assertEquals(coparentTextProblem(t), null, t);
  }
  for (const t of ["حولي فلوس المدرسة", "حسابك في البنك", "رفعت قضية"]) assertEquals(coparentTextProblem(t) === null, false, t);
});

Deno.test("happy path: approved, a pending coparent_sync row to the other parent only, never claims delivery", () => withMesh("1", async () => {
  const { p, rows, asked } = port();
  const r = await execMessageCoparent("u-mama", { ...base, at: "2026-12-20T09:00:00+02:00" }, p, approve, NOW);
  assert(r.startsWith("scheduled"), r);
  assertStringIncludes(r, "لسه ماوصلتش");
  assertEquals(rows.length, 1);
  assertEquals(asked, ["u-baba"]);
  assertEquals(rows[0].to_user_id, "u-baba");
  assertEquals(rows[0].from_user_id, "u-mama");
  assertEquals(rows[0].family_id, "famA");
  assertEquals(rows[0].handoff_kind, "coparent_sync");
  assertEquals(rows[0].cross_home_child_only, true);
  assertEquals(rows[0].subject_person_id, "p-yousef");
  assertEquals(rows[0].status, "pending");
  assertEquals(rows[0].payload.domain, "child_school");
  assertEquals(rows[0].payload.child_name, "يوسف");
  assert(!r.includes("famB") && !r.includes("بابا") && !r.includes("u-baba"), r);
}));

Deno.test("no approval in the current message: the exact text is shown and nothing is written", () => withMesh("1", async () => {
  for (const said of [undefined, "", "ابعت للوالد التاني إن يوسف عنده امتحان الأحد رجعه بدري", "لا"]) {
    const { p, rows } = port();
    const r = await execMessageCoparent("u-mama", base, p, said, NOW);
    assert(r.startsWith("approval"), r);
    assertStringIncludes(r, base.text);
    assertEquals(rows.length, 0);
  }
}));

Deno.test("no custody link or an inactive schedule: refused, nothing written", () => withMesh("1", async () => {
  const none = port({ kids: [] }); // الاستعلام بيرجّع بس الربط الفعّال والجدول المعتمد
  assertStringIncludes(await execMessageCoparent("u-mama", base, none.p, approve, NOW), "مفيش ربط حضانة");
  assertEquals(none.rows.length, 0);
  const unlinked = port({ linked: false }); // الداتابيز رفضت zad_handoff_are_coparents
  assertStringIncludes(await execMessageCoparent("u-mama", base, unlinked.p, approve, NOW), "مفيش والد تاني");
  assertEquals(unlinked.rows.length, 0);
  assertStringIncludes(await execMessageCoparent("u-mama", base, port({ sender: null }).p, approve, NOW), "للعيلات");
}));

Deno.test("money labelled as school, and private life, are refused by the text itself", () => withMesh("1", async () => {
  const bad = [
    "ابعتلي نفقة يوسف قبل أول الشهر", "ادفع مصاريف المدرسة ١٠٠٠ جنيه", "حوّل لي الفلوس بتاعة الدرس",
    "مراتك الجديدة مش بتحب يوسف", "رايح فين اليومين دول وبتسهر مع مين", "المحامي هيكلمك في القضية",
    "صحّي يوسف ٧ الصبح منبه",
  ];
  for (const text of bad) {
    const { p, rows } = port();
    const r = await execMessageCoparent("u-mama", { ...base, domain: "child_school", text }, p, approve, NOW);
    assertStringIncludes(r, "مرفوض");
    assertEquals(rows.length, 0, text);
  }
  const wrongDomain = port();
  assertStringIncludes(await execMessageCoparent("u-mama", { ...base, domain: "financial" }, wrongDomain.p, approve, NOW), "مرفوض");
  assertEquals(wrongDomain.rows.length, 0);
}));

Deno.test("a minor cannot send", () => withMesh("1", async () => {
  const teen = mk("u-teen", "منى", "child", "famA", { memberKind: "child" });
  const { p, rows } = port({ sender: teen });
  assertStringIncludes(await execMessageCoparent("u-teen", base, p, approve, NOW), "القاصر");
  assertEquals(rows.length, 0);
}));

Deno.test("harsh text is held for a calmer wording; as_is plus approval sends the original", () => withMesh("1", async () => {
  const harsh = { ...base, text: "يا غبي نسيت دوا يوسف تاني" , domain: "child_medicine" };
  const a = port();
  const r = await execMessageCoparent("u-mama", harsh, a.p, approve, NOW);
  assert(r.startsWith("calmer"), r);
  assertEquals(a.rows.length, 0);
  const b = port();
  assert((await execMessageCoparent("u-mama", { ...harsh, as_is: true }, b.p, approve, NOW)).startsWith("scheduled"));
  assertEquals(b.rows[0].payload.message, harsh.text);
}));

Deno.test("two children, two possible recipients, or an unknown name: asks or refuses, never guesses", () => withMesh("1", async () => {
  const two = port({ kids: [yousef, salma] });
  assert((await execMessageCoparent("u-mama", { ...base, child: "" }, two.p, approve, NOW)).startsWith("ambiguous"));
  assert((await execMessageCoparent("u-mama", { ...base, child: "كريم" }, two.p, approve, NOW)).startsWith("no_child"));
  assertEquals((await execMessageCoparent("u-mama", { ...base, child: "سلمى" }, two.p, approve, NOW)).startsWith("scheduled"), true);
  assertEquals(two.rows[0].subject_person_id, "p-salma");
  const rec = port({ kids: [{ ...yousef, parents: [baba, baba2] }] });
  assertStringIncludes(await execMessageCoparent("u-mama", base, rec.p, approve, NOW), "مش قادر أحدد المستلم");
  assertEquals(rec.rows.length, 0);
}));

Deno.test("a third person is never reachable: the recipient is only what the server found", () => withMesh("1", async () => {
  const { p, rows } = port();
  // أي to/user/family من الموديل بيتجاهل.
  const r = await execMessageCoparent("u-mama", { ...base, to: "u-stranger", user_id: "u-stranger", family_id: "famZ" }, p, approve, NOW);
  assert(r.startsWith("scheduled"), r);
  assertEquals(rows[0].to_user_id, "u-baba");
  assertEquals(rows[0].family_id, "famA");
}));

Deno.test("a failed insert is reported, not hidden", () => withMesh("1", async () => {
  const r = await execMessageCoparent("u-mama", base, port({ insertErr: "boom" }).p, approve, NOW);
  assertStringIncludes(r, "boom");
  assert(!r.startsWith("scheduled"));
}));

Deno.test("flag off: refused, nothing read, not offered, not hinted", async () => {
  await withMesh("0", async () => {
    let read = 0;
    const p: CoParentPort = { coparentHome: async () => { read++; return null; }, areCoparents: async () => { read++; return true; }, insert: async () => { read++; return null; } };
    assertStringIncludes(await execMessageCoparent("u-mama", base, p, approve, NOW), "مرفوض");
    assertEquals(read, 0);
    assertEquals(intentToolHints("قول لطليقي إن يوسف عنده دكتور بكرة").includes("message_coparent"), false);
    assertEquals(scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "message_coparent"), false);
  });
  await withMesh("1", () => {
    assert(intentToolHints("قول لطليقي إن يوسف عنده دكتور بكرة").includes("message_coparent"));
    assertEquals(intentToolHints("قول لماما تجيب العيش").includes("message_coparent"), false);
    assert(scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "message_coparent"));
  });
  assert(MUTATING_TOOLS.includes("message_coparent"));
  assert((await validateTool("message_coparent", base, null, freshContext("u"))).ok);
  assertEquals((await validateTool("message_coparent", { ...base, text: "" }, null, freshContext("u"))).ok, false);
});

Deno.test("delivery: only the other parent, titled with the sender and the child, held in their quiet hours", async () => {
  const row: DueHandoff = {
    id: "h1", from_user_id: "u-mama", to_user_id: "u-baba", created_at: "2026-12-19T08:00:00Z", respects_quiet_hours: true, handoff_kind: "coparent_sync",
    payload: { message: "الامتحان الأحد", deliver_at: "2026-12-19T09:00:00Z", child_name: "يوسف" },
  };
  const run = (quiet: boolean) => {
    const state = new Map([["h1", "pending"]]);
    const sent: Array<[string, string, string]> = [];
    const p: HandoffDeliveryPort = {
      pending: async () => state.get("h1") === "pending" ? [row] : [],
      claim: async (id) => { if (state.get(id) !== "pending") return false; state.set(id, "delivered"); return true; },
      release: async () => {}, expire: async () => {},
      recipientClock: async (u) => { assertEquals(u, "u-baba"); return { tz: "Africa/Cairo", quiet: () => quiet }; },
      senderName: async () => "ماما",
      send: async (u, t, b) => { sent.push([u, t, b]); return "sent"; },
    };
    return { p, sent, state };
  };
  const quiet = run(true);
  assertEquals((await deliverDueHandoffs(quiet.p, NOW)).deferred, 1);
  assertEquals(quiet.sent.length, 0);
  assertEquals(quiet.state.get("h1"), "pending");
  const d = run(false);
  assertEquals((await deliverDueHandoffs(d.p, NOW)).delivered, 1);
  assertEquals(d.sent, [["u-baba", "ماما — عن يوسف", "الامتحان الأحد"]]);
});
