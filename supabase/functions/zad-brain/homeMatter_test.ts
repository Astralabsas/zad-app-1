// Made-up family: Karim and Hala, and their child.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { NO_PRICE_REPLY } from "./engineGuard.ts";
import {
  homeMatterTurn, isRepairVisit, keepPrivate, matterAnswer, matterAside, matterQuestion, matterSaid, refreshMatters, repairMoney, repairQuestion, THINGS, waiterKnown,
} from "./homeMatter.ts";

const said = (m: string) => matterSaid(m).map((s) => `${s.thing?.key ?? "?"}:${s.state}${s.daysAgo ? `:${s.daysAgo}` : ""}`).join(" ");
const FRIDGE = "التلاجة عطلت من ساعتين، وفيها دوا أمي ولحمة، والفني بيقول مش هييجي غير يوم الاتنين بين ١٢ و٣ العصر. ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١. نعمل إيه؟";

Deno.test("what broke, leaked or was cut, and what came back", async () => {
  const cases: Array<[string, string]> = [
    [FRIDGE, "fridge:broken"], ["التلاجة عطلت نعمل ايه؟", "fridge:broken"], ["تلاجتنا باظت امبارح", "fridge:broken:1"],
    ["الثلاجة خربت", "fridge:broken"], ["عطلت التلاجة", "fridge:broken"], ["التلاجة مش بتبرد بقالها ٣ أيام", "fridge:broken:3"],
    ["الغسالة مابتشتغلش", "washer:broken"], ["الغسالة بتسرب مية", "washer:leaking"], ["الفريزر وقف", "freezer:broken"],
    ["البوتاجاز مش بيولع", "cooker:broken"], ["السخان بينقط", "heater:leaking"], ["المكيف خربان من يومين", "ac:broken:2"],
    ["المكيف تعطل", "ac:broken"], ["تكييف الصالة عطلان", "ac:broken"], ["العربية عطلت مني في الطريق", "car:broken"],
    ["العربية عطلت وهي عند الميكانيكي", "car:broken"], ["سيارتي ما تشتغل", "car:broken"], ["قفل الباب اتكسر", "door:broken"],
    ["باب الشقة مش بيقفل", "door:broken"], ["الأسانسير عطلان", "lift:broken"], ["النور قطع", "power:cut"], ["قطع النور", "power:cut"],
    ["الكهرباء مقطوعة", "power:cut"], ["المية مقطوعة من الصبح", "water:cut"], ["المويه مقطوعه", "water:cut"], ["النت فاصل", "net:cut"],
    ["مفيش نت في البيت", "net:cut"], ["النت مش شغال", "net:cut"], ["ريحة غاز في المطبخ", "gas:leaking"], ["الغاز بيسرب", "gas:leaking"],
    ["التلاجة اتصلحت", "fridge:fixed"], ["صلحنا التلاجة ودفعت ٥٠٠", "fridge:fixed"], ["الفني صلح التلاجة", "fridge:fixed"],
    ["التكييف الفني صلحه", "ac:fixed"], ["تصلحت الثلاجة", "fridge:fixed"], ["النور رجع", "power:fixed"], ["المية جت", "water:fixed"],
    ["رجع النت", "net:fixed"], ["الفني صلحها ودفعت ١٢٠٠ كاش والضمان ٣ شهور", "?:fixed"], ["اتصلحت الحمد لله", "?:fixed"],
    ["التلاجة اتصلحت بس رجعت عطلت", "fridge:broken"], ["التلاجة كانت عطلانة واتصلحت", "fridge:fixed"],
    ["التلاجة عطلت تاني بعد ما الفني صلحها", "fridge:broken"], ["قول لهالة إن التلاجة عطلت", "fridge:broken"],
    ["دفعت ١٢٠٠ على تصليح التلاجة واتصلحت", "fridge:fixed"], ["الفني جه عشان التلاجة، وصلحها", "?:fixed"], ["بابا صلحها", "?:fixed"],
  ];
  for (const [m, want] of cases) {
    assertEquals(said(m), want, m);
    if (want.includes("fixed")) continue;
    const d = db(); // recognised is not enough: the turn keeps it
    await say(d, KARIM, m);
    assertEquals(d.tables.zad_memory.length, 1, `kept: ${m}`);
  }
});

Deno.test("traps: negated, past, asked, conditional, somebody else's, or not the thing itself", () => {
  for (
    const m of [
      "التلاجة ماعطلتش", "التلاجة مش عطلانة", "التلاجة عطلت؟", "هي التلاجة عطلانة؟", "التلاجة اتصلحت؟", "التلاجة اتصلحت بكام؟",
      "لو التلاجة عطلت أعمل إيه؟", "التلاجة عطلت الشهر اللي فات", "التلاجة كانت عطلانة", "تلاجة أمي عطلت", "التلاجة عند أمي عطلت",
      "النور قاطع عند الجيران", "أخويا عربيته عطلت", "المصعد عطلان في الشغل", "الأكل اللي في التلاجة خرب", "إيه اللي في التلاجة؟",
      "قطعت النت عشان غالي", "وقف التكييف", "العربية وقفت قدام البيت", "النور اللي في الأوضة مش شغال", "نور تعبانة شوية",
      "الفني هيصلحها بكرة", "الفني ماصلحهاش", "لسه ماتصلحتش", "الموبايل وقع والراجل صلحه", "اشتغلت النهارده كتير", "رجعت من الشغل",
      "عايز أشتري تلاجة", "التلاجة فاضية", "هات مية", "خايف التلاجة تعطل", "عربية أخويا اتصلحت", "قول لأحمد عربيته اتصلحت",
      "تلاجة أمي الفني صلحها", "غسالتهم اتصلحت", "سخانها اتصلح",
    ]
  ) assertEquals(said(m), "", m);
});

Deno.test("asked for it to stay between us", () => {
  for (const m of ["ماتقولش لحد", "التلاجة عطلت بس ده بيني وبينك", "خليها ليا", "ده سر", "لا تقول لأحد"]) assert(keepPrivate(m), m);
  for (const m of ["التلاجة عطلت", "السرير اتكسر", "قول لهالة التلاجة عطلت"]) assert(!keepPrivate(m), m);
});

Deno.test("questions about a matter, and the ones that are not", () => {
  const q = (m: string) => {
    const a = matterQuestion(m);
    return a && `${a.about}:${a.thing ?? "-"}`;
  };
  const cases: Array<[string, string | null]> = [
    ["إيه أخبار موضوع التلاجة؟", "news:fridge"], ["أخبار التلاجة؟", "news:fridge"], ["التلاجة اتصلحت؟", "news:fridge"], ["اتصلحت؟", "news:-"],
    ["الفني جاي امتى؟", "news:-"], ["الفني جه؟", "news:-"], ["فني التلاجة جاي امتى؟", "news:fridge"], ["متى يجي الفني؟", "news:-"],
    ["وش صار على الثلاجة؟", null], ["النت رجع؟", "news:net"], ["النور رجع ولا لسه", "news:power"], ["مين هيستنى الفني؟", "who:-"],
    ["مين اللي هيستنى الفني يوم الاتنين؟", "who:-"], ["مين فينا هيبقى في البيت يوم الاتنين يستنى الفني؟", "who:-"], ["أنا من الصبح بستنى الفني", null],
    ["ضمان التلاجة لحد إمتى؟", "guarantee:fridge"], ["الضمان لحد إمتى؟", "guarantee:-"],
    ["إيه اللي في التلاجة؟", null], ["التلاجة فيها إيه؟", null], ["إيه أخبار الأكل اللي في التلاجة؟", null], ["عندي إيه في التلاجة؟", null],
    ["صرفت كام على التلاجة؟", null], ["التلاجة اتصلحت", null], ["إيه الأخبار؟", null], ["أخبار ماما إيه؟", null],
    ["هالة ومريم ردوا عليك؟ مين هيستنى الفني؟", null],
  ];
  for (const [m, want] of cases) assertEquals(q(m), want, m);
});

Deno.test("money: what the repair costs, what is there, and what is missing", () => {
  assertEquals(repairMoney(["طب قارنلي", "الفني كلمني وقال الكباس محروق والتصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١. أعمل إيه؟"]), { cost: 3800, have: 2400, short: 1400 });
  assertEquals(repairMoney(["التصليح هيكلف ٣ آلاف"]), { cost: 3000, have: null, short: null });
  assertEquals(repairMoney(["التلاجة عطلت من ٣ أيام"]), { cost: null, have: null, short: null });
});

Deno.test("a repair visit by its title", () => {
  for (const t of ["فني التلاجة", "الفني", "تصليح التكييف", "ميعاد السباك"]) assert(isRepairVisit(t), t);
  for (const t of ["مقابلة شغل", "دكتور أسنان", "فنيلة"]) assert(!isRepairVisit(t), t);
});

// ── a small database ──
type Row = Record<string, unknown>;
const KARIM = "karim", HALA = "hala", KID = "kid", TZ = "Africa/Cairo", NOW = Date.parse("2026-12-26T15:00:00Z"), VISIT = "2026-12-28T10:00:00Z";
function db(extra: Record<string, Row[]> = {}, family = true) {
  const tables: Record<string, Row[]> = {
    family_members: family
      ? [[KARIM, "كريم", "admin"], [HALA, "هالة", "member"], [KID, "يوسف", "child"]].map(([user_id, alias, role]) => ({ user_id, alias, role, family_id: "f", is_home: true }))
      : [],
    zad_memory: [], zad_appointments: [], zad_agent_handoffs: [], zad_maintenance_items: [], zad_chat_turns: [],
    zad_decision_log: [], zad_users: [{ id: KARIM, currency: "EGP" }, { id: HALA, currency: "EGP" }], ...extra,
  };
  const from = (name: string) => {
    let rows = tables[name] ?? [], patch: Row | null = null;
    const q: Record<string, unknown> = {};
    const where = (f: (r: Row) => boolean) => (rows = rows.filter(f), q);
    Object.assign(q, {
      select: () => q, order: () => q, limit: () => q,
      eq: (k: string, v: unknown) => where((r) => r[k] === v), neq: (k: string, v: unknown) => where((r) => r[k] !== v),
      is: (k: string, v: unknown) => where((r) => (r[k] ?? null) === v), not: (k: string) => where((r) => r[k] != null),
      in: (k: string, v: unknown[]) => where((r) => v.includes(r[k])),
      gt: (k: string, v: string) => where((r) => String(r[k]) > v), gte: (k: string, v: string) => where((r) => String(r[k]) >= v),
      like: (k: string, v: string) => where((r) => String(r[k]).startsWith(v.replace("%", ""))),
      or: (s: string) => where((r) => s.split(",").some((c) => String(r[c.split(".eq.")[0]]) === c.split(".eq.")[1])),
      update: (p: Row) => (patch = p, q),
      insert: (r: Row) => (r = { id: `n${(tables[name] ??= []).length + 1}`, superseded_by: null, ...r }, tables[name].push(r), rows = [r], q),
      then: (ok: (v: unknown) => unknown) => (patch && rows.forEach((r) => Object.assign(r, patch)), ok({ data: rows, error: null })),
    });
    return q;
  };
  const rpc = (_: string, a: { p_memory: string; p_share: boolean }) => {
    const row = tables.zad_memory.find((r) => r.id === a.p_memory)!;
    row.family_id = a.p_share ? "f" : null;
    return Promise.resolve({ data: { ok: true } });
  };
  // deno-lint-ignore no-explicit-any
  return { tables, sb: { from, rpc } as any };
}
type Db = ReturnType<typeof db>;
const say = async (d: Db, who: string, message: string, o: { asked?: string; morning?: string; reply?: string; tools?: string[]; at?: number; dialect?: "EG" | "SA" } = {}) => {
  const t = await homeMatterTurn(d.sb, who, {
    message, asked: o.asked ?? "", mayWrite: true, payDay: 1, tz: TZ, morning: o.morning ? { question: o.morning } : null,
    dialect: () => Promise.resolve(o.dialect ?? "EG"), nowMs: o.at ?? NOW,
  });
  return t && { ...t, sent: t.reply ?? await t.finish(t.clean(o.reply ?? "تمام."), o.tools ?? []) };
};
const ask = (d: Db, who: string, m: string, at = NOW) => matterAnswer(d.sb, who, matterQuestion(m)!, TZ, at);

Deno.test("from «عطلت» to «صلحها»: one note, and what the other adult is told on the way", async () => {
  const d = db();
  assertEquals(await ask(d, HALA, "إيه أخبار موضوع التلاجة؟"), null);
  const first = await say(d, KARIM, FRIDGE, { reply: "سجلت إن التلاجة عطلانة. حط اللحمة عند حد قريب." });
  assert(first!.sent.startsWith("حط اللحمة") && first!.sent.includes("وعرّفت البيت"), first!.sent);
  assert((await first!.finish("", [])).includes("التلاجة عطلانة"), "a turn without a model still answers");
  assertEquals(d.tables.zad_memory.map((r) => [r.scope, r.note, r.family_id]), [["home_matter:fridge", "التلاجة عطلانة من 26 ديسمبر.", "f"]]);

  d.tables.zad_appointments.push({ user_id: KARIM, title: "فني التلاجة", starts_at: VISIT, status: "upcoming" }, { user_id: HALA, title: "مقابلة شغل", starts_at: VISIT, status: "upcoming" });
  await refreshMatters(d.sb, KARIM, TZ);
  assertEquals((await say(d, KARIM, "التلاجة عطلانة"))!.sent, "تمام.", "said twice is one note and no second sentence");
  assertEquals(d.tables.zad_memory.length, 1);
  d.tables.zad_agent_handoffs.push(
    { family_id: "f", handoff_kind: "agent_ask", status: "done", from_user_id: KARIM, to_user_id: HALA, created_at: "2026-12-26T16:00:00Z",
      payload: { question: "تقدري تستني الفني يوم الاتنين؟", answer: "أقدر أستنى الفني بس من ١٢ ونص بعد الامتحان" } },
  );

  const news = await ask(d, HALA, "إيه أخبار موضوع التلاجة؟");
  assert(news!.includes("لسه عطلانة") && news!.includes("28 ديسمبر الساعة 12:00") && news!.includes("اللي هيستناه: إنت"), news!);
  assert(!/2400|٢٤٠٠|دوا|امتحان|مقابلة/.test(news!), news!);
  assertEquals(await ask(d, KID, "أخبار التلاجة؟"), null);

  const change = await say(d, KARIM, "الفني كلمني وقال الكباس محروق والتصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١. أعمل إيه؟");
  for (const part of ["التصليح 3800 ومعاك 2400، يعني ناقص 1400", "القبض يوم 1، بعد 6 أيام، وميعاد الفني قبله بـ4 أيام", "رد هالة: «أقدر", "28 ديسمبر"]) {
    assert(change!.block.includes(part), `${part}\n${change!.block}`);
  }
  // A free customer's history is four turns: at «قارنلي» the amounts come from the saved turns.
  d.tables.zad_chat_turns.push({ user_id: KARIM, role: "user", created_at: "2026-12-26T14:59:00Z", text: "التصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١." });
  assert((await say(d, KARIM, "طب أجيب تلاجة جديدة ولا أصلحها؟ قارنلي", {}))?.block.includes("ناقص 1400") ?? false);
  const hers = await say(d, HALA, "نعمل إيه في موضوع التلاجة؟");
  assert(!/3800|2400|1400|القبض يوم|«/.test(hers!.block), hers!.block);

  const done = await say(d, KARIM, "الفني صلحها ودفعت ١٢٠٠ كاش والضمان ٣ شهور", { at: Date.parse("2026-12-28T12:00:00Z") });
  assert(done!.sent.includes("قفلت موضوع التلاجة: اتصلحت، والضمان لحد 28 مارس 2027"), done!.sent);
  const [note] = d.tables.zad_memory;
  assertEquals([d.tables.zad_memory.length, note.note, note.family_id], [1, "التلاجة اتصلحت يوم 28 ديسمبر. الضمان لحد 28 مارس 2027.", "f"]);
  assertEquals(String(note.valid_until).slice(0, 10), "2027-12-28");
  assertEquals(await ask(d, HALA, "التلاجة اتصلحت؟", Date.parse("2026-12-29T12:00:00Z")), note.note);
  assertEquals(await ask(d, HALA, "ضمان التلاجة لحد إمتى؟", Date.parse("2026-12-29T12:00:00Z")), note.note);
});

Deno.test("private when asked, taken back later, and for someone alone", async () => {
  const d = db();
  const secret = await say(d, KARIM, "العربية عطلت، ماتقولش لحد");
  assert(secret!.sent.includes("بيني وبينك"), secret!.sent);
  assertEquals([d.tables.zad_memory[0].family_id, await ask(d, HALA, "أخبار العربية؟")], [null, null]);
  assert((await ask(d, KARIM, "أخبار العربية؟"))!.includes("عطلانة"));

  const open = await say(d, KARIM, "التلاجة عطلت");
  const back = await say(d, KARIM, "خليها ليا", { asked: open!.sent });
  assert(back!.reply!.includes("التلاجة") && back!.reply!.includes("بيني وبينك"));
  assertEquals(await ask(d, HALA, "أخبار التلاجة؟"), null);

  const single = db({}, false);
  const kept = await say(single, KARIM, "التلاجة عطلت");
  assert(kept!.sent.endsWith("سجّلت إن التلاجة عطلانة."), kept!.sent);
  assertEquals(single.tables.zad_memory[0].family_id, null);
});

Deno.test("mended, and nobody is to know: his own note goes private, hers stays as it is", async () => {
  const d = db();
  await say(d, KARIM, "التلاجة عطلت");
  assert((await say(d, KARIM, "التلاجة اتصلحت بس ماتقولش لحد"))!.sent.endsWith("اتصلحت، والموضوع بيني وبينك."));
  assertEquals([d.tables.zad_memory[0].family_id, await ask(d, HALA, "أخبار التلاجة؟")], [null, null]);
  await say(d, HALA, "الغسالة عطلت");
  await say(d, KARIM, "الغسالة اتصلحت، ماتقولش لهالة");
  assert((await ask(d, HALA, "أخبار الغسالة؟"))!.includes("لسه عطلانة"));
});

Deno.test("each thing has its own note, and «صلحها» with two open closes neither", async () => {
  const d = db();
  await say(d, KARIM, "التلاجة عطلت");
  await say(d, HALA, "الغسالة عطلت");
  assertEquals(d.tables.zad_memory.length, 2);
  await say(d, KARIM, "الفني صلحها");
  assert(d.tables.zad_memory.every((r) => String(r.note).includes("عطلانة")));
  await say(d, KARIM, "الغسالة اتصلحت"); // opened by Hala, closed by Karim
  assert((await ask(d, HALA, "أخبار الغسالة؟"))!.includes("اتصلحت"));
});

Deno.test("another adult's «الفني» without a thing is not taken for the fridge's", async () => {
  const d = db({ zad_appointments: [{ user_id: HALA, title: "الفني", starts_at: VISIT, status: "upcoming" }] });
  await say(d, KARIM, "التلاجة عطلت");
  assert((await ask(d, KARIM, "الفني جاي امتى؟"))!.includes("مفيش ميعاد"));
});

Deno.test("the morning question: yes closes, no keeps it open", async () => {
  for (const [answer, word] of [["أيوه", "اتصلحت"], ["لا لسه مجاش", "عطلانة"], ["آه بس لسه مش شغالة", "عطلانة"]]) {
    const d = db();
    await say(d, KARIM, "التلاجة عطلت");
    await say(d, KARIM, answer, { morning: "الفني جه؟ التلاجة اشتغلت؟" });
    assert(String(d.tables.zad_memory[0].note).includes(word), answer);
  }
});

Deno.test("the guarantee is answered from the maintenance item, also beside another question", async () => {
  const d = db({ zad_maintenance_items: [{ user_id: KARIM, name: "تلاجة", warranty_expiry_date: "2027-03-26" }] });
  assertEquals(await ask(d, KARIM, "الضمان لحد إمتى؟"), "ضمان التلاجة لحد 26 مارس 2027.");
  assertEquals(await ask(d, KARIM, "ضمان الموبايل لحد إمتى؟"), null);
  const both = await say(d, KARIM, "صرفت كام على التلاجة؟ والضمان لحد إمتى؟", {
    reply: "صرفّت على صيانة التلاجة ١٢٠٠ جنيه. بالنسبة للضمان مفيش عندي معلومات عنه.",
  });
  assertEquals(both!.sent, "صرفّت على صيانة التلاجة ١٢٠٠ جنيه.\n\nضمان التلاجة لحد 26 مارس 2027.");
});

Deno.test("nothing is read or said when the talk is about something else", async () => {
  // deno-lint-ignore no-explicit-any
  const none = { from: () => { throw new Error("read"); } } as any;
  assertEquals(await homeMatterTurn(none, KARIM, { message: "ضيف لبن للقايمة", asked: "", mayWrite: true, payDay: null, tz: TZ, dialect: () => Promise.resolve("EG") }), null);
});

Deno.test("Gulf customers read Gulf words", async () => {
  const d = db();
  const sent = (await say(d, KARIM, "الثلاجة خربت", { dialect: "SA" }))!.sent;
  const news = inDialect((await ask(d, HALA, "أخبار الثلاجة؟"))!, "SA");
  const closed = (await say(d, KARIM, "الثلاجة تصلحت", { dialect: "SA" }))!.sent;
  assert(!/التلاجة|عطلانة|لسه|مفيش|ميعاد|اتصلحت|قولّي/.test(`${sent} ${news} ${closed}`), `${sent}\n${news}\n${closed}`);
});

// ── where the matter meets the question between relatives ──
const NADIA = "nadia", Q = "مين فيكم تقدر تستنى الفني يوم الاتنين؟";
const home = (answer: string, from = KARIM, to = HALA, question = Q) => {
  const d = db({ zad_agent_handoffs: [{ family_id: "f", handoff_kind: "agent_ask", status: "done", from_user_id: from, to_user_id: to, created_at: "2026-12-26T16:00:00Z", payload: { free: true, question, answer } }] });
  d.tables.family_members.push({ user_id: NADIA, alias: "ماما نادية", role: "member", family_id: "f", is_home: true });
  return d;
};
const aside = (d: Db, who: string, m: string, answered: string[] = []) => matterAside(d.sb, who, m, answered, () => Promise.resolve(TZ), NOW);

Deno.test("who waits for the technician: a yes answers everyone, a private one only who asked", async () => {
  const d = home("أقدر أستنى الفني بس من ١٢ ونص بعد الامتحان");
  await say(d, KARIM, "التلاجة عطلت");
  for (const who of [KARIM, HALA, NADIA]) assert(await waiterKnown(d.sb, who, "مين هيستنى الفني؟", NOW), who);
  const told = (await ask(d, NADIA, "مين هيستنى الفني؟"))!;
  assert(told.includes("اللي هيستناه: هالة.") && !/امتحان|ونص/.test(told), told);
  assert(!await waiterKnown(d.sb, NADIA, "إيه أخبار التلاجة؟", NOW), "any other question stays with the family question");

  for (const answer of ["أيوه", "أيوه، يوم الاتنين"]) { // all that shareable() stores of «أقدر بس ماتقولش لحد»
    const s = home(answer);
    await say(s, KARIM, "التلاجة عطلت");
    assertEquals([await waiterKnown(s.sb, NADIA, "مين هيستنى الفني؟", NOW), await waiterKnown(s.sb, KARIM, "مين هيستنى الفني؟", NOW)], [false, true], answer);
    for (const m of ["مين هيستنى الفني؟", "أخبار التلاجة؟"]) assert(!/هالة|محدش/.test((await ask(s, NADIA, m))!), m);
    assert((await ask(s, HALA, "مين هيستنى الفني؟"))!.includes("إنت"));
  }
  const no = home("مش هقدر أستنى الفني");
  await say(no, KARIM, "التلاجة عطلت");
  assert(!await waiterKnown(no.sb, NADIA, "مين هيستنى الفني؟", NOW));
});

Deno.test("an answer to a relative closes the matter it is about, and touches no other", async () => {
  const d = db();
  await say(d, KARIM, "التلاجة عطلت");
  const note = () => String(d.tables.zad_memory[0].note);
  assertEquals(await aside(d, HALA, "مش هقدر أستنى الفني، مشغولة", [Q]), null);
  assertEquals(await aside(d, HALA, "لا اشتغلت تاني", ["العربية لسه عطلانة؟"]), null, "«it» is the car");
  assertEquals(await aside(d, HALA, "آه اتصلحت", ["التلاجة اتصلحت؟", "الغسالة اتصلحت؟"]), null, "two things were asked about");
  assertEquals(await aside(d, KID, "آه اتصلحت", ["التلاجة اتصلحت؟"]), null, "a child closes nothing");
  assert(note().includes("عطلانة"), note());
  assertEquals(await aside(d, HALA, "آه اتصلحت الحمد لله والضمان ٣ شهور", ["التلاجة اتصلحت؟"]), "قفلت موضوع التلاجة: اتصلحت، والضمان لحد 26 مارس 2027.");
  assert(note().startsWith("التلاجة اتصلحت يوم"), note());
});

Deno.test("told to a relative through Zad, or after the free quota: kept, and said", async () => {
  const d = db();
  assertEquals(await aside(d, KARIM, "قول لهالة إن التلاجة عطلت"), "سجّلت إن التلاجة عطلانة وعرّفت البيت. لو تفضّلها خاصة قولّي «خليها ليا».");
  assert((await ask(d, HALA, "أخبار التلاجة؟"))!.includes("عطلانة"));
  // deno-lint-ignore no-explicit-any
  const none = { from: () => { throw new Error("read"); } } as any;
  assertEquals(await matterAside(none, KARIM, "سجل ٥٠ قهوة", [], () => Promise.reject(new Error("read"))), null);
});

Deno.test("no answer from the model: the facts, with the visit written in this turn", async () => {
  const d = db();
  await say(d, KARIM, "التلاجة عطلت");
  d.tables.zad_chat_turns.push({ user_id: KARIM, role: "user", created_at: "2026-12-26T14:59:00Z", text: "التصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١." });
  const COMPARE = "طب أجيب تلاجة جديدة ولا أصلحها؟ قارنلي";
  for (const reply of ["", "مقارنة سريعة:"]) {
    const sent = await (await say(d, KARIM, COMPARE))!.finish(reply, []);
    assert(sent.includes("ناقص 1400") && sent.includes("مقدرتش أجاوبه"), sent);
  }
  const priced = await (await say(d, KARIM, COMPARE))!.finish(NO_PRICE_REPLY.ar, []);
  assert(priced.includes("ناقص 1400") && priced.endsWith(NO_PRICE_REPLY.ar), priced);
  assertEquals(await (await say(d, KARIM, COMPARE))!.finish("مقارنة سريعة:\n- تصليحها 3800.", []), "مقارنة سريعة:\n- تصليحها 3800.");
  assertEquals(await (await say(d, KARIM, "ازيك", { asked: "التلاجة لسه عطلانة" }))!.finish("", []), "", "another subject is not answered with the fridge");

  const turn = (await say(d, KARIM, "الفني جاي يوم الاتنين الساعة ١٢"))!;
  d.tables.zad_appointments.push({ user_id: KARIM, title: "الفني", starts_at: VISIT, status: "upcoming" });
  assert((await turn.finish("", ["add_appointment"])).includes("ميعاد الفني الاثنين 28 ديسمبر"));
});

Deno.test("pipes, leaks, a dead AC and a finished repair are heard; look-alikes are not", () => {
  const read = (m: string) => matterSaid(m).map((s) => `${s.thing?.key}:${s.state}`).join();
  for (const [m, want] of [
    ["ماسورة تحت الحوض بتنقط", "plumbing:leaking"], ["الحنفية بتهرب مية", "plumbing:leaking"],
    ["المواسير باظت", "plumbing:broken"], ["الخزان اتصلح", "plumbing:fixed"], ["التكييف طفى فجأة", "ac:broken"],
    ["المكيف يطلع هوا حار", "ac:broken"], ["الغسالة تعدّل حالها", "washer:fixed"], ["الفني خلص التلاجة", "fridge:fixed"],
  ]) assertEquals(read(m), want, m);
  for (const m of [
    // leaking
    "هربت من الشغل", "الواد هرب من المدرسة", "الولد بيهرب من المذاكرة", "هو دايما يهرب من الكلام", "القطة تهرب كل شوية",
    "خزان الجيران يهرب موية", "السخان عند ماما بيهرب", "العيال بتهرب من النوم",
    // plumbing
    "الحنفية جديدة", "الحنفية اللي في المحل بتنقط", "خزان الجيران باظ", "اشتريت حنفية للمطبخ", "السيفون ب ٢٠٠ جنيه",
    "عايزين ماسورة جديدة", "حنفيتهم مكسورة", "الخزان مليان",
    // the AC
    "الجو برا بيطلع هوا حار", "الفرن يطلع هوا حار", "النار طفت فجأة", "الواد طفى الشمع فجأة", "المروحة بتطلع هوا حار",
    "المكيف طفيته عشان البرد", "تكييف المحل طفى فجأة", "مكيف الجيران يطلع هوا حار",
    // fixed
    "الميعاد تعدل", "الجدول تعدل امبارح", "السنترال تعدل", "الباب لسه ما تعدل", "السباك خلص ومشي", "الفني خلص الشاي",
    "الواد خلص الغسالة", "عمو خلص الواجب",
  ]) assertEquals(read(m), "", m);
});

Deno.test("a leaking pipe is kept as one matter and closed by «الفني جه؟»", async () => {
  const d = db();
  await say(d, KARIM, "الحنفية بتنقط");
  assert(String(d.tables.zad_memory[0].note).startsWith("السباكة بتسرّب"));
  await say(d, KARIM, "أيوه", { morning: repairQuestion(THINGS.find((t) => t.key === "plumbing")!) });
  assert(String(d.tables.zad_memory[0].note).startsWith("السباكة اتصلحت"));
});

// ── repair memory ──
const DAY = 86_400_000;

Deno.test("fixed with a guarantee and 600 paid, broken again after 40 days: sentence a and row says lost", async () => {
  const d = db();
  const openedAt = Date.parse("2026-11-10T10:00:00Z");
  const closedAt = Date.parse("2026-11-12T10:00:00Z");
  const againAt = closedAt + 40 * DAY;

  await say(d, KARIM, "الغسالة عطلت", { at: openedAt });
  await say(d, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠، ضمان ٣ شهور", { at: closedAt });

  assertEquals(d.tables.zad_decision_log.length, 1);
  const [row] = d.tables.zad_decision_log;
  assertEquals(
    {
      user_id: row.user_id, label: row.label, decided_at: row.decided_at,
      one_time_cost: row.one_time_cost, kind: row.kind, reviews: row.reviews, result: row.result,
    },
    {
      user_id: KARIM, label: "تصليح الغسالة", decided_at: new Date(openedAt).toISOString(),
      one_time_cost: 600, kind: null, reviews: 2, result: null,
    },
  );

  const again = await say(d, KARIM, "الغسالة عطلت", { at: againAt });
  assert(
    again!.sent.includes("اتصلحت يوم 12 نوفمبر ولسه في الضمان لحد 12 فبراير 2027: كلّم اللي صلّحها قبل ما تدفع."),
    again!.sent,
  );
  assertEquals(row.result, "lost");
  assertEquals(row.result_at, new Date(againAt).toISOString());

  // Masculine follows the thing («اتصلح», «صلّحه») and Gulf wording swaps Egyptian words.
  const g = db({ zad_users: [{ id: KARIM, currency: "SAR" }] });
  await say(g, KARIM, "المكيف تعطل", { at: openedAt, dialect: "SA" });
  await say(g, KARIM, "المكيف تصلح ودفعت ٦٠٠، ضمان ٣ شهور", { at: closedAt, dialect: "SA" });
  const againAc = await say(g, KARIM, "المكيف تعطل", { at: againAt, dialect: "SA" });
  assert(
    againAc!.sent.includes("تصلح يوم 12 نوفمبر وللحين في الضمان إلى 12 فبراير 2027: كلّم اللي صلّحه قبل ما تدفع."),
    againAc!.sent,
  );
});

Deno.test("fixed without a guarantee, broken again after 60 days: sentence b with money; sister hears b without money", async () => {
  const closedAt = Date.parse("2026-11-12T10:00:00Z");
  const againAt = closedAt + 60 * DAY;

  // Owner hears sentence b with money and row becomes lost.
  const d1 = db();
  await say(d1, KARIM, "الغسالة عطلت", { at: closedAt - 2 * DAY });
  await say(d1, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt });
  const karimAgain = await say(d1, KARIM, "الغسالة عطلت", { at: againAt });
  assert(
    karimAgain!.sent.includes("دي تاني مرة في شهرين، وآخر تصليح كان بـ600 جنيه: اسأل عن تمن الجديد قبل ما تدفع تصليح تاني."),
    karimAgain!.sent,
  );
  assertEquals(d1.tables.zad_decision_log[0].result, "lost");

  // Sister hears sentence b without money; Karim's row is not read or changed.
  const d2 = db();
  await say(d2, KARIM, "الغسالة عطلت", { at: closedAt - 2 * DAY });
  await say(d2, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt });
  const halaAgain = await say(d2, HALA, "الغسالة عطلت", { at: againAt });
  assert(
    halaAgain!.sent.includes("دي تاني مرة في شهرين: اسأل عن تمن الجديد قبل ما تدفع تصليح تاني."),
    halaAgain!.sent,
  );
  assert(!/600|٦٠٠|جنيه/.test(halaAgain!.sent), halaAgain!.sent);
  assertEquals(d2.tables.zad_decision_log[0].result, null);

  // Gulf customer hears Gulf words and SAR currency; masculine uses «ده تاني عطل» -> «هذا ثاني عطل».
  const g = db({ zad_users: [{ id: KARIM, currency: "SAR" }, { id: HALA, currency: "SAR" }] });
  await say(g, KARIM, "المكيف تعطل", { at: closedAt - 2 * DAY, dialect: "SA" });
  await say(g, KARIM, "المكيف تصلح ودفعت ٦٠٠", { at: closedAt, dialect: "SA" });
  const gulfAc = await say(g, KARIM, "المكيف تعطل", { at: againAt, dialect: "SA" });
  assert(
    gulfAc!.sent.includes("هذا ثاني عطل في شهرين، وآخر تصليح كان بـ600 ريال: اسأل عن سعر الجديد قبل ما تدفع تصليح ثاني."),
    gulfAc!.sent,
  );
});

Deno.test("broken again after 300 days: no extra sentence and row stays null; light cut twice: no row, no sentence", async () => {
  const closedAt = Date.parse("2026-11-12T10:00:00Z");
  const d = db();
  await say(d, KARIM, "الغسالة عطلت", { at: closedAt - 2 * DAY });
  await say(d, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt });
  const late = await say(d, KARIM, "الغسالة عطلت", { at: closedAt + 300 * DAY });
  assert(!/تاني مرة|الضمان|600|اسأل عن/.test(late!.sent), late!.sent);
  assertEquals(d.tables.zad_decision_log[0].result, null);

  const svc = db();
  await say(svc, KARIM, "النور قطع", { at: closedAt - DAY });
  await say(svc, KARIM, "النور رجع", { at: closedAt });
  assertEquals(svc.tables.zad_decision_log.length, 0);
  const cutAgain = await say(svc, KARIM, "النور قطع", { at: closedAt + 20 * DAY });
  assert(!/تاني مرة|تاني عطل|الضمان|اسأل عن/.test(cutAgain!.sent), cutAgain!.sent);
  assertEquals(svc.tables.zad_decision_log.length, 0);
});

Deno.test("private repair is not mentioned to a relative; «اتصلحت» said twice writes one row; table error changes nothing else", async () => {
  const closedAt = Date.parse("2026-11-12T10:00:00Z");

  // Private repair: Hala hears nothing about Karim's repair.
  const priv = db();
  await say(priv, KARIM, "الغسالة عطلت، ماتقولش لحد", { at: closedAt - DAY });
  await say(priv, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠، ضمان ٣ شهور، ماتقولش لحد", { at: closedAt });
  const hala = await say(priv, HALA, "الغسالة عطلت", { at: closedAt + 40 * DAY });
  assert(!/الضمان|تاني مرة|600|اتصلحت/.test(hala!.sent), hala!.sent);
  assertEquals(priv.tables.zad_decision_log[0].result, null);

  // «اتصلحت» said twice writes one row.
  const twice = db();
  await say(twice, KARIM, "الغسالة عطلت", { at: closedAt - DAY });
  await say(twice, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt });
  await say(twice, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt + 60_000 });
  assertEquals(twice.tables.zad_decision_log.length, 1);

  // zad_decision_log refusing reads and writes never stops opening or closing the matter.
  const broken = db();
  const realFrom = broken.sb.from;
  broken.sb.from = (name: string) => {
    if (name !== "zad_decision_log") return realFrom(name);
    const fail: Record<string, unknown> = {};
    for (const k of ["select", "order", "limit", "eq", "neq", "is", "not", "in", "gt", "gte", "like", "or", "update", "insert"]) {
      fail[k] = () => fail;
    }
    fail.then = (ok: (v: unknown) => unknown) => ok({ data: null, error: { message: "permission denied" } });
    return fail;
  };
  await say(broken, KARIM, "الغسالة عطلت", { at: closedAt - DAY });
  const closed = await say(broken, KARIM, "الغسالة اتصلحت ودفعت ٦٠٠", { at: closedAt });
  assert(closed!.sent.includes("قفلت موضوع الغسالة: اتصلحت"), closed!.sent);
  assert(String(broken.tables.zad_memory[0].note).startsWith("الغسالة اتصلحت يوم"));
  const reopened = await say(broken, KARIM, "الغسالة عطلت", { at: closedAt + 60 * DAY });
  assert(reopened!.sent.includes("سجّلت إن الغسالة عطلانة"), reopened!.sent);
  assert(reopened!.sent.includes("دي تاني مرة في شهرين: اسأل عن تمن الجديد قبل ما تدفع تصليح تاني."), reopened!.sent);
  assert(String(broken.tables.zad_memory[0].note).startsWith("الغسالة عطلانة من"));
});

Deno.test("10 everyday sentences that must write nothing to zad_decision_log", async () => {
  const sentences = [
    "الغسالة اتصلحت من زمان",
    "غسالة ماما اتصلحت",
    "لو الغسالة اتصلحت هقولك",
    "الغسالة اتصلحت الشهر اللي فات",
    "الغسالة اتصلحت قبل كده",
    "الغسالة ماتصلحتش لسه",
    "الغسالة اتصلحت؟",
    "غسالة الجيران اتصلحت امبارح",
    "الفني هيصلح الغسالة بكرة",
    "يارب الغسالة تتصلح النهارده",
  ];
  for (const m of sentences) {
    const d = db();
    await say(d, KARIM, "الغسالة عطلت");
    await say(d, KARIM, m);
    assertEquals(d.tables.zad_decision_log.length, 0, m);
    assert(String(d.tables.zad_memory[0].note).includes("عطلانة"), m);
  }
});

Deno.test("broken for months is still broken, and fixed months ago is old news", () => {
  for (const m of ["الغسالة عطلانة من شهور", "التكييف عطلان من سنتين", "الغسالة عطلت من 3 شهور"]) assertEquals(matterSaid(m).length, 1, m);
  for (const m of ["الغسالة اتصلحت من شهور", "الغسالة اتصلحت من سنة"]) assertEquals(matterSaid(m), [], m);
});
