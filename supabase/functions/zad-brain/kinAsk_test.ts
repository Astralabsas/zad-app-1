import { assert, assertEquals } from "jsr:@std/assert";
import type { FamilyPartner } from "../_shared/familyRelay.ts";
import { answerKin, type KinHome, type KinPort, parseOrder } from "./kinAsk.ts";
import type { SharedTurn } from "./sharedConversation.ts";

const person = (userId: string, alias: string, role: string, extra: Partial<FamilyPartner> = {}): FamilyPartner => ({
  userId, memberId: `m-${userId}`, alias, role, chatId: null, ...extra,
});
const DAD = person("dad", "سامر", "admin"), MUM = person("mum", "ندى", "member"), KID = person("kid", "تيم", "child");
const CHILD = "عايز أشتري لعبة بـ٥٠٠ جنيه ابعت لبابا يوافق";

function world(opts: { partners?: FamilyPartner[]; admin?: boolean; history?: SharedTurn[] } = {}) {
  const partners = opts.partners ?? [DAD, MUM, KID];
  const saved: string[][] = [], requests: Array<Record<string, string>> = [], sent: string[][] = [];
  const home: KinHome = {
    familyId: "f1", memberId: "m-me", admin: opts.admin ?? false, speakerRole: null, partners,
    adults: new Set(partners.filter((p) => p.role !== "child").map((p) => p.userId)),
    admins: new Set(partners.filter((p) => p.role === "admin").map((p) => p.userId)),
  };
  const port: KinPort = {
    home: () => Promise.resolve(home),
    dialect: () => Promise.resolve("EG"),
    history: () => Promise.resolve(opts.history ?? []),
    saveRelation: (member, relation) => (saved.push([member, relation]), Promise.resolve(`saved: ${member} = ${relation}`)),
    pending: (_f, _m, message) => Promise.resolve(requests.some((r) => r.message === message)),
    request: (row) => (requests.push(row), Promise.resolve(null)),
    relay: (to, text) => (sent.push([to, text]), Promise.resolve("sent: ok")),
  };
  return { port, saved, requests, sent };
}

const after = (order: string, question: string): SharedTurn[] => [{ role: "user", text: order }, { role: "assistant", text: question }];

Deno.test("the child's sentence parses with the item, the amount and who", () => {
  assertEquals(parseOrder(CHILD), { kind: "purchase", to: "بابا", item: "لعبة", amount: 500 });
  assertEquals(parseOrder("عايز أشتري لعبة بـ٥٠٠"), null);
});

Deno.test("an unknown «بابا» is asked once with the adults, never the child", async () => {
  const w = world();
  const r = await answerKin(CHILD, w.port);
  assertEquals(r?.reply, "بابا يبقى مين: سامر ولا ندى؟");
  assertEquals([w.saved, w.requests], [[], []]);
});

Deno.test("one candidate is still asked, yes or no, and «آه» carries the order", async () => {
  const q = (await answerKin(CHILD, world({ partners: [DAD, KID] }).port))!.reply;
  assertEquals(q, "بابا هو سامر؟ (آه ولا لأ)");
  const w = world({ partners: [DAD, KID], history: after(CHILD, q) });
  const r = await answerKin("آه", w.port);
  assertEquals(w.saved, [["سامر", "father"]]);
  assertEquals(w.requests.length, 1);
  assert(r!.reply.includes("سامر") && r!.reply.includes("مستني الموافقة"), r!.reply);
});

Deno.test("the name stores the relation and the request has the shape the family screen and the decision read", async () => {
  const q = "بابا يبقى مين: سامر ولا ندى؟";
  const w = world({ history: after(CHILD, q) });
  const r = await answerKin("سامر", w.port);
  assertEquals(w.saved, [["سامر", "father"]]);
  const [row] = w.requests;
  assertEquals([row.family_id, row.sender_id, row.message_type, row.message], ["f1", "m-me", "PURCHASE_REQUEST", "عايز أشتري لعبة بـ500"]);
  assertEquals(JSON.parse(row.metadata), { amount: 500, status: "PENDING", kind: "purchase" });
  assertEquals(r!.executed[0].tool, "purchase_request");
});

Deno.test("when «بابا» is not the admin, the child is told who approves", async () => {
  const w = world({ history: after(CHILD, "بابا يبقى مين: سامر ولا ندى؟") });
  const r = await answerKin("ندى", w.port);
  assert(r!.reply.includes("سامر") && !r!.reply.includes("ندى"), r!.reply);
});

Deno.test("a stored relation is not asked again, and a repeat adds no second request", async () => {
  const w = world({ partners: [{ ...DAD, relation: "father" }, MUM, KID] });
  const first = await answerKin(CHILD, w.port);
  await answerKin(CHILD, w.port);
  assert(first!.reply.includes("مستني الموافقة"), first!.reply);
  assertEquals(w.requests.length, 1);
});

Deno.test("an adult's message waits for the answer, then goes through the relay", async () => {
  const order = "قول لماما إني هتأخر";
  const asked = await answerKin(order, world({ admin: true, partners: [MUM, KID, person("a", "هبة", "member")] }).port);
  assertEquals(asked?.reply, "ماما يبقى مين: ندى ولا هبة؟");
  const w = world({ admin: true, partners: [MUM, KID, person("a", "هبة", "member")], history: after(order, asked!.reply) });
  await answerKin("هي ندى", w.port);
  assertEquals(w.saved, [["ندى", "mother"]]);
  assertEquals(w.sent, [["ندى", "هتأخر"]]);
});

Deno.test("an answer that is not a name, and a name after another reply, are left to the normal path", async () => {
  const q = "بابا يبقى مين: سامر ولا ندى؟";
  for (const [message, history] of [["مش عارف", after(CHILD, q)], ["آه", after(CHILD, q)], ["سامر", after(CHILD, "تمام")]] as const) {
    const w = world({ history: [...history] });
    assertEquals(await answerKin(message, w.port), null, message);
    assertEquals([w.saved, w.requests], [[], []], message);
  }
});

Deno.test("a message to a known name is not ours", async () => {
  assertEquals(await answerKin("قول لندى إني هتأخر", world().port), null);
});

Deno.test("a name, or a known role, that says mother is not offered as «بابا», and the admin comes first", async () => {
  const partners = [
    person("n", "ماما نادية", "member"),
    person("h", "هالة", "member", { householdRole: "wife" }),
    person("s", "شادي", "member"),
    person("a", "سامر", "admin"),
    KID,
  ];
  const r = await answerKin(CHILD, world({ partners }).port);
  assertEquals(r?.reply, "بابا يبقى مين: سامر ولا شادي؟");
});

Deno.test("«ماما» keeps the one called so and drops a known father", async () => {
  const partners = [person("a", "سامر", "admin", { householdRole: "father" }), person("n", "ماما نادية", "member"), KID];
  const r = await answerKin("عايز أشتري لعبة بـ٥٠٠ جنيه ابعت لماما توافق", world({ partners }).port);
  assert(!r?.reply.includes("سامر"), r?.reply);
});
