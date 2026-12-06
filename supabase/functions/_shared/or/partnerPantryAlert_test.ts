import { assertEquals } from "jsr:@std/assert@1";
import { alertPartnersOfShortage, type PartnerAlertPort, type PartnerPrefs } from "./partnerPantryAlert.ts";
import type { FamilyPartner } from "../familyRelay.ts";

const NOON = Date.UTC(2026, 10, 30, 10, 0, 0); // 12:00 Cairo
const MIDNIGHT = Date.UTC(2026, 10, 30, 22, 30, 0); // 00:30 Cairo
const partner = (id: string): FamilyPartner => ({ userId: id, memberId: `m${id}`, alias: id, role: "member", chatId: null });
const prefs: PartnerPrefs = { tz: "Africa/Cairo", sleepBed: null, sleepWake: null, muted: false };

function fake(over: Partial<PartnerAlertPort> & { granted?: Record<string, boolean>; sent?: Record<string, number> } = {}) {
  const inserts: Array<{ user_id: string; message: string; dedupe_key: string; bot_push: true }> = [];
  const readPrefsFor: string[] = [];
  const port: PartnerAlertPort = {
    partners: () => Promise.resolve([partner("a"), partner("b")]),
    ownerAlias: () => Promise.resolve("سارة"),
    pantryGranted: (v) => Promise.resolve(over.granted?.[v] ?? false),
    prefs: (id) => {
      readPrefsFor.push(id);
      return Promise.resolve(prefs);
    },
    sentSince: (id) => Promise.resolve(over.sent?.[id] ?? 0),
    insert: (row) => {
      inserts.push(row);
      return Promise.resolve(null);
    },
    ...over,
  };
  return { port, inserts, readPrefsFor };
}

Deno.test("only the consenting partner gets the alert, and nothing else is read about the other", async () => {
  const f = fake({ granted: { a: true } });
  const stats = await alertPartnersOfShortage(f.port, "owner", ["لبن", "عيش"], NOON);
  assertEquals(stats, { partner_sent: 1, partner_not_allowed: 1 });
  assertEquals(f.inserts.length, 1);
  assertEquals(f.inserts[0].user_id, "a");
  assertEquals(f.inserts[0].message, "سارة ناقص عنده: لبن، عيش");
  assertEquals(f.inserts[0].bot_push, true);
  assertEquals(f.inserts[0].dedupe_key.startsWith("partner_pantry:owner:"), true);
  assertEquals(f.readPrefsFor, ["a"]);
});

Deno.test("cap, quiet hours, mute and write failure never send", async () => {
  const capped = fake({ granted: { a: true, b: true }, sent: { a: 2, b: 5 } });
  assertEquals(await alertPartnersOfShortage(capped.port, "o", ["لبن"], NOON), { partner_capped: 2 });
  const quiet = fake({ granted: { a: true, b: true } });
  assertEquals(await alertPartnersOfShortage(quiet.port, "o", ["لبن"], MIDNIGHT), { partner_quiet: 2 });
  const muted = fake({ granted: { a: true, b: true }, prefs: () => Promise.resolve({ ...prefs, muted: true }) });
  assertEquals(await alertPartnersOfShortage(muted.port, "o", ["لبن"], NOON), { partner_muted: 2 });
  const failing = fake({ granted: { a: true, b: true }, insert: () => Promise.resolve("boom") });
  assertEquals(await alertPartnersOfShortage(failing.port, "o", ["لبن"], NOON), { partner_failed: 2 });
  assertEquals(capped.inserts.length + quiet.inserts.length + muted.inserts.length, 0);
});

Deno.test("no items means nothing is read or sent", async () => {
  const f = fake({ granted: { a: true } });
  assertEquals(await alertPartnersOfShortage(f.port, "o", ["", " "], NOON), {});
  assertEquals(f.inserts.length, 0);
});

Deno.test("item 48: partner who is fasting is treated as quiet until maghrib", async () => {
  const hold = { alert_hold_from: "04:30:00", alert_hold_to: "18:15:00", alert_hold_until: "2027-02-20" };
  const fasting = Date.parse("2027-02-10T12:00:00Z");
  const t = fake({ granted: { a: true, b: true }, prefs: () => Promise.resolve({ ...prefs, hold }) });
  assertEquals(await alertPartnersOfShortage(t.port, "o", ["لبن"], fasting), { partner_quiet: 2 });
  assertEquals(t.inserts.length, 0);
});
