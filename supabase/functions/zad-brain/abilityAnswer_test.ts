import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { FamilyPartner } from "../_shared/familyRelay.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { answerAbility, mayAskAbility } from "./abilityAnswer.ts";
import type { FamilyTurnPort } from "./familyQuestionTurn.ts";
import { parseRelay } from "./fastPath.ts";

const NOW = Date.parse("2026-12-29T12:00:00Z");
const daysAgoIso = (d: number) => new Date(NOW - d * 86_400_000).toISOString();

function fakeSbOffers(rows: Array<{ user_id: string; created_at: string }>, fail = false): SupabaseClient {
  return {
    from(table: string) {
      assertEquals(table, "zad_notification_offers");
      let filterUid: string | null = null;
      const chain = {
        select(_cols: string) {
          return chain;
        },
        eq(col: string, val: string) {
          if (col === "user_id") filterUid = val;
          return chain;
        },
        order(_col: string, _opts?: unknown) {
          return chain;
        },
        limit(_n: number) {
          if (fail) return Promise.resolve({ data: null, error: { message: "db_down" } });
          const matched = rows
            .filter((r) => filterUid === null || r.user_id === filterUid)
            .map((r) => ({ created_at: r.created_at }));
          return Promise.resolve({ data: matched, error: null });
        },
      };
      return chain;
    },
  } as unknown as SupabaseClient;
}

function makeFamilyPort(partners: FamilyPartner[], speakerRole: string | null = "husband") {
  const relayCalls: Array<{ to: string; text: string }> = [];
  const port: FamilyTurnPort = {
    relay(to: string, text: string) {
      relayCalls.push({ to, text });
      return Promise.resolve("sent");
    },
    who: {
      sender: () => Promise.resolve({ memberId: "m-self", familyId: "f-1", alias: "رامي" }),
      partners: () => Promise.resolve(partners),
      speakerRole: () => Promise.resolve(speakerRole),
    },
    withoutAccount: () => Promise.resolve([]),
    asks: {} as FamilyTurnPort["asks"],
    lastSaid: () => Promise.resolve(null),
  };
  return { port, relayCalls };
}

const partner = (over: Partial<FamilyPartner>): FamilyPartner => ({
  userId: "u-2",
  memberId: "m-2",
  alias: "نورة",
  role: "member",
  relation: null,
  label: null,
  aliases: [],
  householdRole: null,
  chatId: 12345,
  ...over,
});

// ── (a) "Do you read app notifications?" ───────────────────────────────────────────────────────────

Deno.test("notifications ability: recent offers shows count + last date, no closed-permission warning", async () => {
  const sb = fakeSbOffers([
    { user_id: "u-1", created_at: daysAgoIso(2) },
    { user_id: "u-1", created_at: daysAgoIso(5) },
    { user_id: "u-1", created_at: daysAgoIso(1) },
    { user_id: "u-other", created_at: daysAgoIso(0) },
  ]);

  for (const q of [
    "بتقرا إشعارات التطبيقات؟",
    "هل تقرأ إشعارات الموبايل؟",
    "تقرأ اشعارات الجوال؟",
    "بتشوف إشعارات التطبيقات؟",
    "تقدر تقرا الإشعارات عندي؟",
    "زاد بيقرا إشعارات التطبيقات؟",
  ]) {
    assert(mayAskAbility(q), `mayAskAbility should be true: ${q}`);
    const res = await answerAbility(sb, "u-1", q, { now: NOW });
    assert(res !== null, `expected reply for: ${q}`);
    assertEquals(res.kind, "ability:notifications");
    assertStringIncludes(res.reply, "البنك");
    assertStringIncludes(res.reply, "التسوق");
    assertStringIncludes(res.reply, "المحادثات");
    assertStringIncludes(res.reply, "3 عرض");
    assertStringIncludes(res.reply, "2026-12-28");
    assert(!res.reply.includes("مقفولة"), "should not warn closed when offers arrived in last 7 days");
  }
});

Deno.test("notifications ability: old offers (>7 days) warns permission may be closed and gives exact Flutter path", async () => {
  const sb = fakeSbOffers([
    { user_id: "u-1", created_at: daysAgoIso(12) },
    { user_id: "u-1", created_at: daysAgoIso(20) },
  ]);
  const res = await answerAbility(sb, "u-1", "بتقرا إشعارات التطبيقات؟", { now: NOW });
  assert(res !== null);
  assertEquals(res.kind, "ability:notifications");
  assertStringIncludes(res.reply, "2 عرض");
  assertStringIncludes(res.reply, "2026-12-17");
  assertStringIncludes(res.reply, "مقفولة");
  assertStringIncludes(res.reply, "الإعدادات ← الفلوس ← «السماح بقراءة الإشعارات»");
  assertStringIncludes(res.reply, "«اللي زاد بيقراه ويعرفه» ← «قراءة الإشعارات»");

  // Exact Flutter UI labels survive inDialect for Gulf users
  const gulf = inDialect(res.reply, "SA", res.names);
  assertStringIncludes(gulf, "«السماح بقراءة الإشعارات»");
  assertStringIncludes(gulf, "«اللي زاد بيقراه ويعرفه»");
  assertStringIncludes(gulf, "«قراءة الإشعارات»");
});

Deno.test("notifications ability: zero offers and DB error both degrade cleanly with exact Flutter path", async () => {
  const emptyRes = await answerAbility(fakeSbOffers([]), "u-1", "هل تقرأ إشعارات الموبايل؟", { now: NOW });
  assert(emptyRes !== null);
  assertStringIncludes(emptyRes.reply, "مقفولة");
  assertStringIncludes(emptyRes.reply, "«السماح بقراءة الإشعارات»");

  const errRes = await answerAbility(fakeSbOffers([], true), "u-1", "بتقرا إشعارات التطبيقات؟", { now: NOW });
  assert(errRes !== null);
  assertStringIncludes(errRes.reply, "البنك");
  assertStringIncludes(errRes.reply, "«السماح بقراءة الإشعارات»");
});

Deno.test("notifications ability: minor account never has notifications read", async () => {
  const sb = fakeSbOffers([], true); // must not even fail on DB
  const res = await answerAbility(sb, "u-kid", "بتقرا إشعارات التطبيقات؟", { isMinor: true, now: NOW });
  assert(res !== null);
  assertEquals(res.kind, "ability:notifications");
  assertStringIncludes(res.reply, "حساب الطفل");
});

Deno.test("notifications ability: unrelated notification messages return null", async () => {
  const sb = fakeSbOffers([]);
  for (const q of [
    "اقفل الإشعارات",
    "إشعارات زاد مش بتوصل",
    "وصلي إشعار من البنك",
    "غير صوت الإشعارات",
    "قراءة التنبيهات صوتياً",
    "امسح الإشعارات القديمة",
  ]) {
    assertEquals(await answerAbility(sb, "u-1", q, { now: NOW }), null, `should be null: ${q}`);
  }
});

// ── (b) "Can you message my <relative>?" ───────────────────────────────────────────────────────────

Deno.test("message relative: matching partner asks confirmation and never sends", async () => {
  const { port, relayCalls } = makeFamilyPort([partner({ alias: "نورة", relation: "wife" })]);
  const sb = fakeSbOffers([]);

  const plainAsk = await answerAbility(sb, "u-1", "تقدر تبعت لمراتي؟", { familyPort: port, familyOn: true });
  assert(plainAsk !== null);
  assertEquals(plainAsk.kind, "ability:message_relative");
  assertStringIncludes(plainAsk.reply, "نورة");
  assert(plainAsk.names.includes("نورة"));
  assertEquals(relayCalls.length, 0);

  const withMsg = await answerAbility(sb, "u-1", "تقدر تقول لمراتي تصحيني الساعة 7؟", {
    familyPort: port,
    familyOn: true,
  });
  assert(withMsg !== null);
  assertEquals(withMsg.kind, "ability:message_relative");
  assertStringIncludes(withMsg.reply, "نورة");
  assertStringIncludes(withMsg.reply, "تصحيني الساعة 7");
  assert(withMsg.names.includes("نورة"));
  assert(withMsg.names.includes("تصحيني الساعة 7"));
  assertEquals(relayCalls.length, 0);
});

Deno.test("message relative: unmatched relative + 1 adult member asks ONE question and preserves embedded message", async () => {
  const { port, relayCalls } = makeFamilyPort([partner({ alias: "نورة", relation: null, householdRole: null })]);
  const sb = fakeSbOffers([]);

  const simple = await answerAbility(sb, "u-1", "ينفع تكلم زوجتي؟", { familyPort: port, familyOn: true });
  assert(simple !== null);
  assertEquals(simple.kind, "ability:message_relative");
  assertStringIncludes(simple.reply, "تقصد «نورة»؟");
  assertEquals(relayCalls.length, 0);

  const embedded = await answerAbility(sb, "u-1", "ينفع تكلم مراتي وتقولها تصحيني الساعة 7؟", {
    familyPort: port,
    familyOn: true,
  });
  assert(embedded !== null);
  assertEquals(embedded.kind, "ability:message_relative");
  assertStringIncludes(embedded.reply, "تقصد «نورة»");
  assertStringIncludes(embedded.reply, "تصحيني الساعة 7");
  assert(embedded.names.includes("نورة"));
  assert(embedded.names.includes("تصحيني الساعة 7"));
  assertEquals(relayCalls.length, 0);

  // inDialect preserves member name AND quoted message verbatim
  const gulf = inDialect(embedded.reply, "SA", embedded.names);
  assertStringIncludes(gulf, "نورة");
  assertStringIncludes(gulf, "تصحيني الساعة 7");
});

Deno.test("message relative: unmatched relative + multiple adults lists all adults and never sends", async () => {
  const { port, relayCalls } = makeFamilyPort([
    partner({ userId: "u-2", memberId: "m-2", alias: "نورة" }),
    partner({ userId: "u-3", memberId: "m-3", alias: "سالم" }),
    partner({ userId: "u-4", memberId: "m-4", alias: "زياد", role: "child" }),
  ]);
  const res = await answerAbility(fakeSbOffers([]), "u-1", "تقدر توصل رسالة لبابا إني وصلت؟", {
    familyPort: port,
    familyOn: true,
  });
  assert(res !== null);
  assertStringIncludes(res.reply, "نورة");
  assertStringIncludes(res.reply, "سالم");
  assert(!res.reply.includes("زياد"), "child account must not be listed");
  assertStringIncludes(res.reply, "إني وصلت");
  assertEquals(relayCalls.length, 0);
});

Deno.test("message relative: zero adult members explains how to invite from عيلتي", async () => {
  const { port, relayCalls } = makeFamilyPort([]);
  const res = await answerAbility(fakeSbOffers([]), "u-1", "هل تقدر تبعت رسالة لماما؟", {
    familyPort: port,
    familyOn: true,
  });
  assert(res !== null);
  assertEquals(res.kind, "ability:message_relative");
  assertStringIncludes(res.reply, "«عيلتي»");
  assertEquals(relayCalls.length, 0);
});

Deno.test("message relative: direct sends, minor accounts, child targets, and unrelated sentences return null", async () => {
  const { port, relayCalls } = makeFamilyPort([
    partner({ alias: "نورة", relation: "wife" }),
    partner({ userId: "u-3", memberId: "m-3", alias: "طارق", relation: "brother" }),
  ]);
  const sb = fakeSbOffers([]);

  // Minor caller
  assertEquals(
    await answerAbility(sb, "u-kid", "تقدر تبعت لماما؟", { familyPort: port, familyOn: true, isMinor: true }),
    null,
  );
  // Child target
  assertEquals(
    await answerAbility(sb, "u-1", "تقدر تبعت لابني؟", { familyPort: port, familyOn: true }),
    null,
  );
  // Direct send commands handled by normal send path (parseRelay / readAsk / readOrders)
  for (const q of [
    "ابعت لمراتي إني جاي",
    "قول لماما إني وصلت",
    "اسأل نورة هترجع امتى؟",
    "كلم طارق يجيب العيش",
    "ممكن تبعت لأخويا هيرجع امتى؟",
  ]) {
    assertEquals(await answerAbility(sb, "u-1", q, { familyPort: port, familyOn: true }), null, `should defer to normal path: ${q}`);
  }
  // Everyday non-family / non-ability negatives
  for (const q of [
    "تقدر تبعت لمديري إيميل؟",
    "ينفع تكلم صاحبي؟",
    "تقدر تبعت رسالة للبنك؟",
    "مراتي جابت عيش النهارده",
    "كلمت أخويا امبارح",
    "أختي مسافرة بكرة",
  ]) {
    assertEquals(await answerAbility(sb, "u-1", q, { familyPort: port, familyOn: true }), null, `should be null: ${q}`);
  }
  assertEquals(relayCalls.length, 0);
});

Deno.test("what the customer is told to write is sent by the relay as it is, in both dialects", async () => {
  for (const alias of ["نورة", "البندري"]) {
    const { port } = makeFamilyPort([partner({ alias, relation: null, householdRole: null })]);
    const res = await answerAbility(fakeSbOffers([]), "u-1", "تقدر تبعت لخالتي تصحيني الساعة 7؟", { familyPort: port, familyOn: true });
    assert(res !== null);
    for (const country of ["EG", "SA"] as const) {
      const line = /«(ابعت [^»]+)»/.exec(inDialect(res.reply, country, res.names))?.[1] ?? "";
      assertEquals(parseRelay(line), { kind: "relay", to: alias, text: "تصحيني الساعة 7" }, `${country}: ${line}`);
    }
  }
});

Deno.test("two questions in one message get two answers", async () => {
  const { port } = makeFamilyPort([partner({ alias: "نورة", relation: null, householdRole: null })]);
  const res = await answerAbility(fakeSbOffers([]), "u-1", "بتقرا النوتفكيشن بتاعت التطبيقات و تقدر تبعت لخالتي تصحيني 6", {
    familyPort: port, familyOn: true, now: NOW,
  });
  assert(res !== null);
  assertStringIncludes(res.reply, "رسايل البنك");
  assertStringIncludes(res.reply, "تقصد «نورة»");
});
