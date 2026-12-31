// One reader, one sentence, one claim for due bills (dueBills.ts): which bills are said, each once per stage,
// the wording per dialect, and a read error that must not turn into silence.
import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { billsText, claimBill, type DueBill, dueBills, formatRenewalAlert } from "./dueBills.ts";

type Row = Record<string, unknown>;
const I = (s: string) => `⁨${s}⁩`; // the isolate every name and amount is wrapped in

/** In-memory fake: select + eq chains, a zad_job_sends upsert that ignores duplicates, and rpc returning the stored due_date. */
function fakeSb(tables: Record<string, Row[]>, failTable?: string) {
  const sent: Row[] = [];
  const sb = {
    from(table: string) {
      if (table === "zad_job_sends") {
        return {
          upsert(row: Row) {
            return {
              select: () => {
                const dup = sent.some((r) => r.job === row.job && r.user_id === row.user_id && r.ref === row.ref && r.day === row.day);
                if (!dup) sent.push(row);
                return Promise.resolve({ data: dup ? [] : [{ job: row.job }], error: null });
              },
            };
          },
        };
      }
      const filters: Array<[string, unknown]> = [];
      const q = {
        select: () => q,
        eq: (k: string, v: unknown) => { filters.push([k, v]); return q; },
        then(ok: (v: unknown) => unknown) {
          if (table === failTable) return Promise.resolve({ data: null, error: { message: "boom" } }).then(ok);
          const data = (tables[table] ?? []).filter((r) => filters.every(([k, v]) => r[k] === v));
          return Promise.resolve({ data, error: null }).then(ok);
        },
      };
      return q;
    },
    rpc: (_name: string, args: Row) => Promise.resolve({ data: args.p_due_date, error: null }),
  };
  return { sb: sb as unknown as SupabaseClient, sent };
}

const TODAY = "2026-05-10";
const tables: Record<string, Row[]> = {
  zad_subscriptions: [
    { id: "s-tomorrow", user_id: "u1", is_active: true, title: "Streamer", amount: 45, renewal_date: "2026-05-11", due_day: null, billing_cycle: "MONTHLY" },
    { id: "s-two", user_id: "u1", is_active: true, title: "Cloudy", amount: 60, renewal_date: "2026-05-12", due_day: null, billing_cycle: "MONTHLY" },
    { id: "s-far", user_id: "u1", is_active: true, title: "Gymlet", amount: 300, renewal_date: "2026-05-30", due_day: null, billing_cycle: "MONTHLY" },
    { id: "s-once", user_id: "u1", is_active: true, title: "Old fee", amount: 80, renewal_date: "2026-04-20", due_day: null, billing_cycle: "ONE_TIME" },
    { id: "s-yday", user_id: "u1", is_active: true, title: "Yesterdays", amount: 20, renewal_date: "2026-05-09", due_day: null, billing_cycle: "MONTHLY" },
  ],
  zad_obligations: [
    { id: "o-rent", user_id: "u1", active: true, title: "Rent", amount: 3500, recurrence: "once", due_day: null, due_date: "2026-05-11" },
    { id: "o-passed", user_id: "u1", active: true, title: "Passed rent", amount: 3500, recurrence: "once", due_day: null, due_date: "2026-05-09" },
  ],
};

Deno.test("due bills: tomorrow and in two days are kept, far or one-time past are not, back keeps only subscriptions", async () => {
  const { sb } = fakeSb(tables);
  const now = (await dueBills(sb, "u1", TODAY)).map((b) => b.title);
  assertEquals(now, ["Streamer", "Rent", "Cloudy"]);
  const back = await dueBills(sb, "u1", TODAY, 2);
  assertEquals(back.map((b) => [b.title, b.daysLeft]), [["Yesterdays", -1], ["Streamer", 1], ["Rent", 1], ["Cloudy", 2]]);
  assert(!back.some((b) => b.title === "Passed rent"), "an obligation is never said after its day");
});

Deno.test("a bill is claimed once per stage: ahead, then today, and a second path gets false", async () => {
  const { sb, sent } = fakeSb(tables);
  const ahead: DueBill = { kind: "subscription", id: "s-tomorrow", title: "Streamer", amount: 45, due: "2026-05-11", daysLeft: 1 };
  assertEquals(await claimBill(sb, "u1", ahead), true);
  assertEquals(await claimBill(sb, "u1", ahead), false, "the other path asking for the same stage");
  assertEquals(await claimBill(sb, "u1", { ...ahead, daysLeft: 0 }), true, "the day itself is a second message");
  assertEquals(sent.map((r) => r.ref), ["sub:s-tomorrow:ahead", "sub:s-tomorrow:today"]);
});

Deno.test("billsText: one line per bill and the closing line, per dialect; passed and amount-less bills", () => {
  const rent: DueBill = { kind: "obligation", id: "o-rent", title: "إيجار", amount: 3500, due: "2026-05-11", daysLeft: 0 };
  const netflix: DueBill = { kind: "subscription", id: "s-n", title: "نتفلكس", amount: 45, due: "2026-05-08", daysLeft: -2 };
  assertEquals(
    billsText([rent, netflix], "EGP", "EG"),
    `${I("إيجار")} ميعاده النهارده (${I("3500 جنيه")})\n${I("نتفلكس")} ميعاده فات من يومين (${I("45 جنيه")})\nلو اتدفعت قولّي أسجّلها.`,
  );
  const spotify: DueBill = { kind: "subscription", id: "s-s", title: "سبوتيفاي", amount: 45, due: "2026-05-11", daysLeft: 1 };
  assertEquals(billsText([spotify], "SAR", "SA"), `${I("سبوتيفاي")} يتجدد بكرة (${I("45 ريال")})\nإذا اندفعت قل لي أسجلها.`);
  const lease: DueBill = { kind: "obligation", id: "o-l", title: "Rent", amount: 1200, due: "2026-05-13", daysLeft: 3 };
  assertEquals(billsText([lease], "SAR", "EN"), `${I("Rent")} is due in 3 days (1200 SAR)\nIf it is paid, tell me and I will record it.`);
  const kira: DueBill = { kind: "obligation", id: "o-k", title: "Kira", amount: 0, due: "2026-05-09", daysLeft: -1 };
  assertEquals(billsText([kira], null, "TR"), `${I("Kira")} dün ödenmeliydi\nÖdendiyse söyle, kaydedeyim.`);
  assertEquals(formatRenewalAlert("obligation", "إيجار", 0, "EGP", -1, "EG"), `${I("إيجار")} ميعاده فات امبارح`);
});

Deno.test("a failed read throws, it is not silence", async () => {
  const { sb } = fakeSb(tables, "zad_subscriptions");
  await assertRejects(() => dueBills(sb, "u1", TODAY), Error, "zad_subscriptions");
});
