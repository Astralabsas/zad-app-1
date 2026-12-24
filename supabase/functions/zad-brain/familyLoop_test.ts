import { assertEquals } from "jsr:@std/assert@1";
import { supabaseAgentAskPort } from "./execAgentAsk.ts";
import { familyHintLines } from "./memoryFixWire.ts";

const NOW = Date.parse("2026-12-24T12:00:00Z");
const ago = (h: number) => new Date(NOW - h * 3_600_000).toISOString();
const names = new Map([["mum", "ماما"], ["dad", "بابا"]]);

// Fake supabase that honours eq/in, so "who sees what" is real; other chain methods pass through.
// deno-lint-ignore no-explicit-any
const fakeSb = (tables: Record<string, any[]>): any => ({
  from: (t: string) => {
    let rows = tables[t] ?? [];
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_, m: string) => {
        if (m === "then") return (res: (v: unknown) => void) => res({ data: rows, error: null });
        return (col: string, v: unknown) => {
          if (m === "eq" && rows.some((r) => col in r)) rows = rows.filter((r) => r[col] === v);
          if (m === "in" && rows.some((r) => col in r)) rows = rows.filter((r) => (v as unknown[]).includes(r[col]));
          return q;
        };
      },
    });
    return q;
  },
});

const ask = (from: string, to: string, status: string, doneH: number | null, answer?: string, question = "الغسالة اتصلحت؟") => ({
  from_user_id: from, to_user_id: to, handoff_kind: "agent_ask", status,
  created_at: ago((doneH ?? 1) + 1), done_at: doneH === null ? null : ago(doneH),
  payload: { question, ...(answer ? { answer } : {}) },
});
const answered = async (rows: unknown[], me: string) =>
  (await familyHintLines(fakeSb({ zad_agent_handoffs: rows as never[] }), me, names, false, NOW) as { asks_answered?: string[] }).asks_answered;

Deno.test("answer: the asker sees it, another member does not", async () => {
  const rows = [ask("dad", "mum", "done", 2, "الفني جه الصبح")];
  assertEquals(await answered(rows, "dad"), ["سألت عقل ماما «الغسالة اتصلحت؟» ورد: الفني جه الصبح"]);
  assertEquals(await answered(rows, "son"), undefined);
  assertEquals(await answered(rows, "mum"), undefined);
});

Deno.test("answer: older than 24h drops; done_at missing falls back to created_at", async () => {
  assertEquals(await answered([ask("dad", "mum", "done", 25, "قديم")], "dad"), undefined);
  assertEquals((await answered([ask("dad", "mum", "done", null, "جديد")], "dad"))?.length, 1);
});

Deno.test("decline: no reason, only that they preferred not to answer", async () => {
  const rows = [ask("dad", "mum", "declined", 1)];
  assertEquals(await answered(rows, "dad"), ["سألت عقل ماما «الغسالة اتصلحت؟» واختار مايردش"]);
});

Deno.test("answer: at most 3, newest first, long question cut to 40", async () => {
  const rows = [5, 1, 3, 2].map((h) => ask("dad", "mum", "done", h, `رد${h}`, "س".repeat(60)));
  const lines = (await answered(rows, "dad"))!;
  assertEquals(lines.map((l) => l.split("ورد: ")[1]), ["رد1", "رد2", "رد3"]);
  assertEquals(lines[0].includes("س".repeat(40) + "…»"), true);
});

// An answer given at once from permission was told in that same turn. Listing it again repeats the same
// text the asker already has, nothing more, so there is no special case for it.
Deno.test("answer: one given at once is listed with the same text only", async () => {
  const row = ask("dad", "mum", "done", 0, "دكتور ١٠ص (من جدولها)");
  assertEquals(await answered([{ ...row, created_at: row.done_at }], "dad"), [
    "سألت عقل ماما «الغسالة اتصلحت؟» ورد: دكتور ١٠ص (من جدولها)",
  ]);
});

Deno.test("settle writes done_at", async () => {
  let patch: Record<string, unknown> = {};
  // deno-lint-ignore no-explicit-any
  const q: any = { update: (p: Record<string, unknown>) => (patch = p, q), eq: () => q, select: () => Promise.resolve({ data: [{ id: "x" }] }) };
  await supabaseAgentAskPort({ from: () => q } as never).settle("x", "delivered", "done", {});
  assertEquals(typeof patch.done_at, "string");
});
