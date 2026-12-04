// المحادثة الحية من ناحية العقل: ساكت في صفحة الدعم وهي مفتوحة، وبيفتحها من open_support_ticket.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { openLiveSupport, relaySupportTurn, SUPPORT_RELAYED_REPLY } from "./supportHandoff.ts";
import { execStoresPlans } from "./execStoresPlans.ts";

function fake(data: unknown) {
  const calls: Array<[string, unknown]> = [];
  // deno-lint-ignore no-explicit-any
  return { calls, sb: { rpc: (n: string, a: unknown) => (calls.push([n, a]), Promise.resolve({ data, error: null })) } as any };
}

Deno.test("support page: relayed while live, normal otherwise, and other surfaces are untouched", async () => {
  assertEquals(await relaySupportTurn(fake({ ok: true }).sb, "u", "support", "ألو"), SUPPORT_RELAYED_REPLY);
  assertEquals(await relaySupportTurn(fake({ ok: false }).sb, "u", "support", "ألو"), null);
  const other = fake({ ok: true });
  assertEquals(await relaySupportTurn(other.sb, "u", undefined, "ألو"), null);
  assertEquals(other.calls.length, 0);
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const turn = src.slice(src.indexOf("async function handleAgentTurn("));
  assert(turn.indexOf("relaySupportTurn(") > 0 && turn.indexOf("relaySupportTurn(") < turn.indexOf("zad_turn_begin"));
});

Deno.test("open_support_ticket live=true opens a handoff on the caller's channel, no email ticket", async () => {
  const f = fake({ ok: true });
  // deno-lint-ignore no-explicit-any
  const ctx = { mutationCount: 0, mutations: [] } as any;
  const out = await execStoresPlans("open_support_ticket", f.sb, "u", { subject: "س", message: "عايز موظف", live: true }, {}, ctx, { source: "telegram" }, {} as never);
  assertStringIncludes(out!, "موظف");
  assertEquals(f.calls, [["zad_support_open_live", { p_user: "u", p_channel: "telegram", p_text: "عايز موظف" }]]);
  assertStringIncludes(await openLiveSupport(fake({ ok: true }).sb, "u", "app_chat", "x"), "المساعدة والدعم");
});
