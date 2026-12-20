// E24.1b — أداتين الشريك: غير مسموح، سقف، ambiguous، إرسال، ومفيش تسريب في المخزون.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { execFamilyRelay, relayFailureReply, supabaseRelayPort, type RelayPort } from "./execFamilyRelay.ts";
import { RELAY_DAILY_CAP, type FamilyPartner } from "../_shared/familyRelay.ts";
import { CHAT_TOOLS } from "./index.ts";
import { freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

const mama: FamilyPartner = { userId: "u-mama", memberId: "m-mama", alias: "ماما", role: "mother", chatId: 777 };
const ahmed: FamilyPartner = { userId: "u-ahmed", memberId: "m-ahmed", alias: "أحمد", role: "brother", chatId: null };
const ali: FamilyPartner = { userId: "u-ali", memberId: "m-ali", alias: "علي", role: "brother", chatId: null };

function port(o: Partial<{ partners: FamilyPartner[]; granted: boolean; rows: Array<{ item_name: string; quantity: number }>; count: number; insertErr: string | null; tgFail: boolean }> = {}) {
  const log = { inserted: [] as any[], own: [] as any[], telegram: [] as Array<[number, string]>, pantryReads: 0, counts: [] as string[] };
  const p: RelayPort = {
    sender: async () => ({ memberId: "m-me", familyId: "fam", alias: "سلمى" }),
    partners: async () => o.partners ?? [mama, ahmed],
    pantryGranted: async () => o.granted ?? false,
    pantryRows: async () => { log.pantryReads++; return o.rows ?? [{ item_name: "رز", quantity: 2 }]; },
    dailyCount: async (_m, since) => { log.counts.push(since); return o.count ?? 0; },
    insertMessage: async (row) => { log.inserted.push(row); return o.insertErr ?? null; },
    homeMemberIds: async () => (o.partners ?? [mama, ahmed]).filter((x) => x.role !== "other_home").map((x) => x.memberId),
    insertPrivate: async (row) => { log.own.push(row); return o.insertErr ?? null; },
    sendTelegram: async (c, t) => { if (o.tgFail) throw new Error("boom"); log.telegram.push([c, t]); },
  };
  return { p, log };
}

Deno.test("relay: send writes the family chat row (relay metadata) and Telegram when bound", async () => {
  const { p, log } = port();
  const r = await execFamilyRelay("relay_to_partner", "u-me", { to: "ماما", text: "هتأخر" }, p, Date.parse("2026-11-30T12:00:00Z"));
  assert(r?.startsWith("sent"));
  assertEquals(log.inserted.length, 1);
  assertEquals(log.inserted[0].sender_id, "m-me");
  assertEquals(log.inserted[0].family_id, "fam");
  assertEquals(JSON.parse(log.inserted[0].metadata), { relay: true, to: "m-mama" });
  assertEquals(log.telegram, [[777, "سلمى: هتأخر"]]);
  assertEquals(log.counts[0], "2026-11-29T12:00:00.000Z");
});

Deno.test("relay: partner without Telegram is chat-only, Telegram failure does not undo the message", async () => {
  const a = port();
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "أحمد", text: "x" }, a.p))?.includes("not_bound"));
  assertEquals(a.log.telegram.length, 0);
  const b = port({ tgFail: true });
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: "x" }, b.p))?.includes("failed"));
  assertEquals(b.log.inserted.length, 1);
});

Deno.test("relay: a partner bound to a group chat gets the family chat row only", async () => {
  const { p, log } = port({ partners: [{ ...mama, chatId: -100123 }] });
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: "x" }, p))?.includes("not_bound"));
  assertEquals(log.telegram.length, 0);
  assertEquals(log.inserted.length, 1);
});

Deno.test("relay: cap blocks without inserting", async () => {
  const { p, log } = port({ count: RELAY_DAILY_CAP });
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: "x" }, p);
  assert(r?.startsWith("capped"));
  assertEquals(log.inserted.length, 0);
});

Deno.test("relay: ambiguous and unknown partner never guess or send", async () => {
  const amb = port({ partners: [ahmed, ali] });
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "brother", text: "x" }, amb.p);
  assert(r?.startsWith("ambiguous"));
  const noHint = await execFamilyRelay("relay_to_partner", "u", { to: "", text: "x" }, amb.p);
  assert(noHint?.startsWith("ambiguous"));
  const none = await execFamilyRelay("relay_to_partner", "u", { to: "خالد", text: "x" }, port().p);
  assert(none?.startsWith("no_partner"));
  assertEquals(amb.log.inserted.length, 0);
});

Deno.test("relay: empty or oversized text is refused, unknown tool is not ours", async () => {
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: " " }, port().p))?.startsWith("مرفوض"));
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: "ا".repeat(501) }, port().p))?.startsWith("مرفوض"));
  assertEquals(await execFamilyRelay("other_tool", "u", {}, port().p), undefined);
});

Deno.test("pantry: granted gives available / missing", async () => {
  const { p } = port({ granted: true });
  assertEquals(await execFamilyRelay("ask_partner_pantry", "u", { to: "ماما", item: "الرز" }, p), "available");
  assertEquals(await execFamilyRelay("ask_partner_pantry", "u", { to: "ماما", item: "سكر" }, p), "missing");
});

Deno.test("pantry: not granted gives the same reply for present and absent items and never reads the pantry", async () => {
  const { p, log } = port({ granted: false });
  const present = await execFamilyRelay("ask_partner_pantry", "u", { to: "ماما", item: "رز" }, p);
  const absent = await execFamilyRelay("ask_partner_pantry", "u", { to: "ماما", item: "كافيار" }, p);
  assert(present?.startsWith("not_allowed"));
  assertEquals(present, absent);
  assertEquals(log.pantryReads, 0);
});

Deno.test("pantry: ambiguous partner is reported before any permission lookup, and pantry never inserts", async () => {
  const { p, log } = port({ partners: [ahmed, ali], granted: true });
  assert((await execFamilyRelay("ask_partner_pantry", "u", { to: "brother", item: "رز" }, p))?.startsWith("ambiguous"));
  const ok = port({ granted: true });
  await execFamilyRelay("ask_partner_pantry", "u", { to: "ماما", item: "رز" }, ok.p);
  assertEquals(log.inserted.length + ok.log.inserted.length, 0);
});

Deno.test("registry: both tools exist, relay is mutating, validators reject empty input", async () => {
  const names = CHAT_TOOLS.map((t) => t.name);
  assert(names.includes("relay_to_partner") && names.includes("ask_partner_pantry"));
  assert(MUTATING_TOOLS.includes("relay_to_partner"));
  assert(!MUTATING_TOOLS.includes("ask_partner_pantry"));
  assertEquals((await validateTool("relay_to_partner", { to: "ماما", text: "" }, null, freshContext("u"))).ok, false);
  assertEquals((await validateTool("relay_to_partner", { to: "ماما", text: "تمام" }, null, freshContext("u"))).ok, true);
  assertEquals((await validateTool("ask_partner_pantry", { to: "ماما" }, null, freshContext("u"))).ok, false);
  assertEquals((await validateTool("ask_partner_pantry", { to: "ماما", item: "رز" }, null, freshContext("u"))).ok, true);
});

Deno.test("relay: resolves 'ماما اللي هي موني' via zad_person_relations and zad_household_members aliases", async () => {
  type Row = Record<string, unknown>;
  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "m-me", family_id: "fam", user_id: "u-me", alias: "ميرو", is_home: true },
      { id: "m-mony", family_id: "fam", user_id: "u-mony", alias: "فرد من العيلة", is_home: true },
    ],
    zad_persons: [
      { id: "p-me", household_id: "fam", display_name: "ميرو", linked_user_id: "u-me", archived_at: null },
      { id: "p-mony", household_id: "fam", display_name: "موني", linked_user_id: "u-mony", archived_at: null },
    ],
    zad_person_relations: [
      { viewer_person_id: "p-me", person_id: "p-mony", relation: "mother", label: "ماما" },
    ],
    zad_household_members: [
      { user_id: "u-me", display_name: "موني", relation: "mother", linked_user_id: null, family_member_id: "m-mony", person_id: "p-mony", archived_at: null },
    ],
    zad_member_relations: [],
    zad_customer_profile: [],
    chat_messages: [],
  };
  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "gte", "like"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
      b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (row: Row) => {
        (tables[table] ??= []).push(row);
        return Promise.resolve({ error: null });
      };
      b.then = (ok: (v: unknown) => unknown) => {
        const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return ok({ data: single ? hit[0] ?? null : hit, count: hit.length, error: null });
      };
      return b;
    },
    rpc: (name: string) => {
      if (name === "zad_family_partners") {
        return Promise.resolve({
          data: [{ user_id: "u-mony", member_id: "m-mony", alias: "فرد من العيلة", role: "member", chat_id: null }],
          error: null,
        });
      }
      return Promise.resolve({ data: null, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  const relayPort = supabaseRelayPort(sb as any);
  for (const target of ["ماما", "موني", "ماما اللي هي موني"]) {
    const r = await execFamilyRelay("relay_to_partner", "u-me", { to: target, text: "وصلت بالسلامة" }, relayPort);
    assert(r?.startsWith("sent"), `failed for "${target}": ${r}`);
  }
  assertEquals(tables.chat_messages.length, 3);
  assertEquals(JSON.parse(String(tables.chat_messages[0].metadata)), { relay: true, to: "m-mony" });
});

Deno.test("relay: a surprise reaches the helper alone, never the family chat", async () => {
  const { p, log } = port({ partners: [mama, ahmed, ali] });
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "أحمد، علي", text: "عيد ميلاد ماما الجمعة، مفاجأة: إنت التورتة" }, p);
  assert(r?.startsWith("sent لـأحمد، علي"), r);
  assertEquals(log.inserted.length, 0);
  assertEquals(log.own.map((x) => x.to_user), ["u-ahmed", "u-ali"]);
});

Deno.test("relay: a surprise is refused for the person it is about, and the rest still get it", async () => {
  const { p, log } = port({ partners: [mama, ahmed] });
  const text = "مفاجأة: عيد ميلاد ماما الجمعة";
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text }, p))?.startsWith("surprise"));
  assertEquals([log.own.length, log.inserted.length, log.telegram.length], [0, 0, 0]);
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "ماما، أحمد", text }, p);
  assert(r?.startsWith("sent لـأحمد.") && r.includes("مااتبعتتش"), r);
  assertEquals(log.own.map((x) => x.to_user), ["u-ahmed"]);
  // التهنئة نفسها مسموحة.
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "ماما", text: "عيد ميلاد سعيد يا ماما" }, p))?.startsWith("sent"));
});

Deno.test("relay: one message to several people lands in the family chat once", async () => {
  const { p, log } = port({ partners: [mama, ahmed, ali] });
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "أحمد، ماما، علي", text: "الغدا جاهز" }, p);
  assert(r?.startsWith("sent لـأحمد، ماما، علي"), r);
  assertEquals(log.inserted.length, 1);
  assertEquals(log.telegram.length, 1);
  // لو الإدخال فشل ماحدش بيتقال عليه «اتبعتت».
  assert(!(await execFamilyRelay("relay_to_partner", "u", { to: "أحمد، علي", text: "x" }, port({ partners: [ahmed, ali], insertErr: "boom" }).p))?.startsWith("sent"));
});

Deno.test("relay: punctuation after the name does not let a surprise through", async () => {
  for (const text of ["مفاجأة لأحمد!", "عيد ميلاد أحمد، ماتقولوش", "سربرايز لأحمد؟"]) {
    const { p, log } = port();
    assert((await execFamilyRelay("relay_to_partner", "u", { to: "أحمد", text }, p))?.startsWith("surprise"), text);
    assertEquals(log.own.length + log.inserted.length, 0);
  }
});

Deno.test("relay: hurtful words are held with a calmer wording, and the sender decides", async () => {
  const text = "انت دايماً بتنسى، هات العيش";
  const send = async (input: Record<string, unknown>) => {
    const { p, log } = port();
    return { r: await execFamilyRelay("relay_to_partner", "u", { to: "ماما", ...input }, p), log };
  };
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  try {
    Deno.env.set("ZAD_FAMILY_MESH", "1");
    const held = await send({ text });
    assert(held.r?.startsWith("calmer") && held.r.includes("هات العيش"));
    assertEquals(relayFailureReply(held.r ?? "")?.includes("هات العيش"), true);
    assertEquals([held.log.inserted.length, held.log.telegram.length], [0, 0]);
    const asIs = await send({ text, as_is: true });
    assert(asIs.r?.startsWith("sent"));
    assertEquals(asIs.log.inserted[0].message, text);
    assert((await send({ text: "هات العيش وانت جاي" })).r?.startsWith("sent"));
    Deno.env.set("ZAD_FAMILY_MESH", "0");
    assert((await send({ text })).r?.startsWith("sent"));
  } finally {
    if (before === undefined) Deno.env.delete("ZAD_FAMILY_MESH");
    else Deno.env.set("ZAD_FAMILY_MESH", before);
  }
});

Deno.test("relay: the whole family is everyone at home: one chat message, each bound Telegram, never another home", async () => {
  const away: FamilyPartner = { userId: "u-x", memberId: "m-x", alias: "نادر", role: "other_home", chatId: 999 };
  for (const to of ["أفراد الأسرة", "العيلة", "كل العيلة", "كلهم", "الكل", "عيلتي", "للأسرة كلها", "لكل أفراد العيلة", "family"]) {
    const { p, log } = port({ partners: [mama, ahmed, ali, away] });
    const r = await execFamilyRelay("relay_to_partner", "u", { to, text: "الغدا جاهز" }, p);
    assert(r?.startsWith("sent لـماما، أحمد، علي"), `${to}: ${r}`);
    assertEquals(log.inserted.length, 1, to);
    assertEquals(log.telegram.map((t) => t[0]), [777], to);
  }
});

Deno.test("relay: the children only, and a family of one is told the truth", async () => {
  const son: FamilyPartner = { ...ali, relation: "son", chatId: 55 };
  const k = port({ partners: [mama, son] });
  assertEquals(await execFamilyRelay("relay_to_partner", "u", { to: "أولادي", text: "الدرس اتلغى" }, k.p), "sent لـعلي");
  assertEquals(k.log.telegram.map((t) => t[0]), [55]);
  for (const [partners, to] of [[[mama], "الأولاد"], [[], "العيلة"]] as const) {
    const q = port({ partners: [...partners] });
    const r = await execFamilyRelay("relay_to_partner", "u", { to, text: "x" }, q.p);
    assertEquals(q.log.inserted.length, 0);
    assert(relayFailureReply(r!)?.includes("لسه مااتبعتتش"), r);
  }
});

Deno.test("relay: «أحمد وماما» reaches both; a name that starts with و stays one name", async () => {
  const a = port();
  assertEquals(await execFamilyRelay("relay_to_partner", "u", { to: "أحمد وماما", text: "x" }, a.p), "sent لـأحمد، ماما");
  const walid: FamilyPartner = { ...ali, alias: "أبو وليد" };
  const b = port({ partners: [walid, ahmed] });
  assert((await execFamilyRelay("relay_to_partner", "u", { to: "أبو وليد", text: "x" }, b.p))?.startsWith("sent (شات"));
  assertEquals(b.log.inserted.length, 1);
});

Deno.test("relay: a surprise for the whole family skips the person it is about", async () => {
  const { p, log } = port({ partners: [mama, ahmed, ali] });
  const r = await execFamilyRelay("relay_to_partner", "u", { to: "العيلة", text: "بنجهز مفاجأة لماما بكرة" }, p);
  assert(r?.includes("مااتبعتتش"), r);
  assertEquals(log.own.map((o) => o.to_user), ["u-ahmed", "u-ali"]);
  assertEquals(log.inserted.length, 0);
});
