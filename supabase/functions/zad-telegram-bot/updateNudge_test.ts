import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { decideReleaseNews, liveVersion, type Person, RELEASE, releaseDone, releaseNews, releaseQuestion, sendRelease, whoToTell } from "./updateNudge.ts";

const on = (userId: string, chatId: number | null = null): Person => ({ userId, chatId });

Deno.test("whoToTell: each person once, on Telegram when linked", () => {
  const people = whoToTell(
    [{ user_id: "a", chat_id: 11 }, { user_id: "b", chat_id: "12" }, { user_id: null, chat_id: 13 }, { user_id: "c", chat_id: null }],
    [{ user_id: "a" }, { user_id: "c" }, { user_id: "c" }, { user_id: null }, { user_id: "d" }],
    [],
  );
  assertEquals(people, [on("a", 11), on("b", 12), on("c"), on("d")]);
  assertEquals(whoToTell([], [], []), []);
});

Deno.test("whoToTell: a child is told on the phone only, because the Telegram text mentions ads", () => {
  const linked = [{ user_id: "kid", chat_id: 1 }, { user_id: "kid2", chat_id: 2 }, { user_id: "mum", chat_id: 3 }];
  assertEquals(whoToTell(linked, [{ user_id: "kid" }], [{ user_id: "kid" }, { user_id: "kid2" }]), [on("mum", 3), on("kid")]);
  assert(!/إعلان/.test(releaseNews("EG").push));
});

/** ports وهمية بتسجّل اللي حصل. */
function fake(opts: { already?: string[]; claimFails?: string[]; blocked?: string[]; push?: Record<string, string>; pushThrows?: string[] } = {}) {
  const log = { telegram: [] as string[], push: [] as string[], released: [] as string[] };
  let now = 0;
  let most = 0;
  const step = async () => {
    most = Math.max(most, ++now);
    await new Promise((r) => setTimeout(r, 2));
    now--;
  };
  return {
    log,
    most: () => most,
    ports: {
      claim: async (p: Person) => {
        await step();
        if (opts.claimFails?.includes(p.userId)) throw new Error("db");
        return !opts.already?.includes(p.userId);
      },
      telegram: async (p: Person) => {
        await step();
        if (opts.blocked?.includes(p.userId)) throw new Error("blocked");
        log.telegram.push(p.userId);
      },
      push: async (p: Person) => {
        await step();
        log.push.push(p.userId);
        if (opts.pushThrows?.includes(p.userId)) throw new Error("fcm");
        return opts.push?.[p.userId] ?? "sent";
      },
      release: async (p: Person) => {
        log.released.push(p.userId);
        await Promise.reject(new Error("release failed"));
      },
    },
  };
}

Deno.test("sendRelease: one way per person, and a blocked bot falls back to the phone", async () => {
  const f = fake({ blocked: ["c"] });
  const r = await sendRelease([on("a", 1), on("b"), on("c", 3)], f.ports);
  assertEquals(r, { telegram: 1, phone: 2, already: 0, failed: 0 });
  assertEquals(f.log, { telegram: ["a"], push: ["b", "c"], released: [] });
});

Deno.test("sendRelease: who already got it gets nothing; who missed it can be tried again; nobody stops the rest", async () => {
  const f = fake({ already: ["a", "b"], claimFails: ["c"], push: { d: "no_tokens" }, pushThrows: ["e"] });
  const r = await sendRelease([on("a", 1), on("b"), on("c"), on("d"), on("e", null), on("f")], f.ports);
  assertEquals(r, { telegram: 0, phone: 1, already: 2, failed: 3 });
  assertEquals(f.log.push.sort(), ["d", "e", "f"]);
  // الحجز بيتفك للي اتحجزله وماوصلوش بس.
  assertEquals(f.log.released.sort(), ["d", "e"]);
});

Deno.test("sendRelease: at most five people at a time", async () => {
  const f = fake();
  const r = await sendRelease(Array.from({ length: 13 }, (_, i) => on(`u${i}`, i % 2 ? i : null)), f.ports);
  assertEquals(r.telegram + r.phone, 13);
  assertEquals(f.most(), 5);
});

Deno.test("the news: what is new, how to update, the owner's closing line, in the account's language", () => {
  const eg = releaseNews("EG");
  for (const line of [RELEASE.ar.title, ...RELEASE.ar.news, RELEASE.ar.howTo, RELEASE.ar.closing]) assertStringIncludes(eg.telegram, line);
  assertStringIncludes(releaseNews("SA").push, "اضغط");
  assert(!/مفيش|دوس/.test(releaseNews("SA").telegram));
  for (const d of ["EN", "TR"] as const) {
    const n = releaseNews(d);
    assert(!/[\u0600-\u06FF]/.test(`${n.title}${n.telegram}${n.push}${n.button}`), d);
  }
  // كلام عميل: من غير لوم ولا كلمة تقنية.
  for (const w of ["مفتاح", "سيرفر", "API", "401", "غلطت"]) assert(!eg.telegram.includes(w) && !eg.push.includes(w), w);
});

Deno.test("the owner sees the exact text and the numbers before sending", () => {
  const q = releaseQuestion([on("a", 1), on("b"), on("c")]);
  const news = releaseNews("EG");
  for (const part of [RELEASE.version, "1 على تليجرام", "2 إشعار", news.telegram, news.push]) assertStringIncludes(q, part);
  assert(q.length < 4096);
  assertEquals(releaseQuestion([]), "مفيش حد مربوط بتليجرام ولا عنده إشعارات.");
  assertEquals(releaseDone({ telegram: 8, phone: 17, already: 0, failed: 0 }), "8 على تليجرام، 17 على الموبايل.");
  assertStringIncludes(releaseDone({ telegram: 0, phone: 0, already: 0, failed: 2 }), "2 ماوصلهمش");
  assertEquals(releaseDone({ telegram: 0, phone: 0, already: 0, failed: 0 }), "مااتبعتش لحد.");
});

Deno.test("liveVersion reads Google Play's version string only", () => {
  const realShape = `<script>AF_initDataCallback({key: 'ds:5', data:[[[1,2]],[[["1.4.4"]],[[[32]]]]]});</script>`;
  const other = `<script>AF_initDataCallback({key: 'ds:5', data:[[["1.4.3"]]]});</script>`;
  assertEquals(liveVersion(realShape), "1.4.4");
  assertEquals(liveVersion(other), "1.4.3");
  assertEquals(liveVersion(`<html><body><h1>Zad</h1></body></html>`), null);
  assertEquals(liveVersion(`[[["Varies with device"]]`), null);
  assertEquals(liveVersion(`[["1.4.4"]]`), null);
  assertEquals(liveVersion(""), null);
});

Deno.test("decideReleaseNews sends once, only when the target version is live", () => {
  assertEquals(decideReleaseNews({ alreadySent: true, live: RELEASE.version }), { send: false, reason: "already_sent" });
  assertEquals(decideReleaseNews({ alreadySent: true, live: null }), { send: false, reason: "already_sent" });
  assertEquals(decideReleaseNews({ alreadySent: false, live: "1.4.3" }), { send: false, reason: "not_live_yet" });
  assertEquals(decideReleaseNews({ alreadySent: false, live: null }), { send: false, reason: "not_live_yet" });
  assertEquals(decideReleaseNews({ alreadySent: false, live: RELEASE.version }), { send: true, reason: "live" });
});
