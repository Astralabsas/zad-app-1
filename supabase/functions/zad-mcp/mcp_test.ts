import { assert, assertEquals } from "jsr:@std/assert@1";
import { handle } from "./mcp.ts";

type Row = Record<string, unknown>;
const NOW = Date.parse("2026-12-20T10:00:00Z");

/** Records filters and rpc calls; every query answers with the table's rows. */
function fake(tables: Record<string, Row[]>, rpc: Record<string, unknown> = {}) {
  const calls: Array<{ fn: string; args: Row }> = [];
  const filters: string[] = [];
  const sb = {
    from(table: string) {
      const rows = tables[table] ?? [];
      // deno-lint-ignore no-explicit-any
      const q: any = {
        then: (f: (v: unknown) => unknown) => Promise.resolve({ data: rows, error: null }).then(f),
        maybeSingle: () => Promise.resolve({ data: rows[0] ?? null, error: null }),
      };
      for (const m of ["select", "or", "eq", "gte", "lte", "not", "in", "order", "limit"]) {
        q[m] = (...a: unknown[]) => (filters.push(`${table}.${m}(${a.join(",")})`), q);
      }
      return q;
    },
    rpc(fn: string, args: Row) {
      calls.push({ fn, args });
      const base: Row = { zad_is_minor_user: false, zad_rate_take: { ok: true }, zad_commit_intent: { ok: true, after: 3 } };
      return Promise.resolve({ data: fn in rpc ? rpc[fn] : base[fn], error: null });
    },
  };
  return { sb, calls, filters };
}

function call(db: ReturnType<typeof fake>, body: unknown, env: Row = {}, auth: string | null = "Bearer good") {
  const vars: Row = { ZAD_MCP: "1", SUPABASE_URL: "https://x.supabase.co", ...env };
  return handle(
    new Request("https://x.supabase.co/functions/v1/zad-mcp", {
      method: "POST",
      headers: auth ? { authorization: auth } : {},
      body: typeof body === "string" ? body : JSON.stringify(body),
    }),
    // deno-lint-ignore no-explicit-any
    { env: (n) => vars[n] as string, sb: db.sb as any, userOf: (t) => Promise.resolve(t === "good" ? "u1" : null), now: () => NOW },
  );
}
const tool = (name: string, args: Row = {}) => ({ jsonrpc: "2.0", id: 1, method: "tools/call", params: { name, arguments: args } });
async function result(r: Response) {
  const { result } = await r.json();
  return { isError: result.isError === true, text: result.content[0].text as string };
}

Deno.test("off by default, and nothing is read", async () => {
  const db = fake({});
  assertEquals((await call(db, tool("get_shopping_list"), { ZAD_MCP: undefined })).status, 404);
  assertEquals(db.calls.length + db.filters.length, 0);
});

Deno.test("no token or a bad one: 401 that points at the sign-in metadata", async () => {
  for (const auth of [null, "Bearer bad"]) {
    const r = await call(fake({}), tool("get_shopping_list"), {}, auth);
    assertEquals(r.status, 401);
    assert(r.headers.get("www-authenticate")!.includes("/functions/v1/zad-mcp/.well-known/oauth-protected-resource"));
  }
});

Deno.test("handshake: version, notification, unknown method, bad json", async () => {
  const db = fake({});
  const init = await (await call(db, { jsonrpc: "2.0", id: 0, method: "initialize", params: { protocolVersion: "2025-03-26" } })).json();
  assertEquals(init.id, 0);
  assertEquals(init.result.protocolVersion, "2025-03-26");
  assertEquals((await call(db, { jsonrpc: "2.0", method: "notifications/initialized" })).status, 202);
  assertEquals((await (await call(db, { jsonrpc: "2.0", id: 1, method: "nope" })).json()).error.code, -32601);
  assertEquals((await call(db, "{")).status, 400);
});

Deno.test("offers are hidden and refused until their own flag is on", async () => {
  const db = fake({});
  const list = await (await call(db, { jsonrpc: "2.0", id: 1, method: "tools/list" })).json();
  assertEquals(list.result.tools.map((t: Row) => t.name), ["get_shopping_list", "add_shopping_item", "get_upcoming_appointments"]);
  assertEquals((await (await call(db, tool("find_offers"))).json()).error.code, -32602);
});

Deno.test("a child's account, or one over the limit, gets nothing", async () => {
  for (const rpc of [{ zad_is_minor_user: true }, { zad_rate_take: { ok: false, reason: "day" } }]) {
    const db = fake({ zad_shopping_list: [{ id: "a", item_name: "milk", quantity: 1 }] }, rpc);
    const r = await result(await call(db, tool("get_shopping_list")));
    assert(r.isError);
    assertEquals(db.filters.length, 0);
  }
});

Deno.test("adding goes through the one door, merges with the open row, and a retry keeps its key", async () => {
  const db = fake({ zad_shopping_list: [{ id: "row9", item_name: "Milk", quantity: 1 }], family_members: [{ family_id: "f1" }] });
  for (let i = 0; i < 2; i++) {
    const r = await result(await call(db, tool("add_shopping_item", { item_name: " milk ", quantity: 2 })));
    assertEquals(JSON.parse(r.text).quantity_on_list, 3);
  }
  const writes = db.calls.filter((c) => c.fn === "zad_commit_intent").map((c) => c.args.p_intent as Row);
  assertEquals(writes.length, 2);
  assertEquals(writes[0].client_event_id, writes[1].client_event_id);
  assertEquals(writes[0].user_id, "u1");
  assertEquals(writes[0].payload, { item_id: "row9", item_name: "milk", quantity: 2 });
  assert(db.filters.some((f) => f.includes("family_id.eq.f1")));
});

Deno.test("bad input and a refusal by the door are errors, never a fake success", async () => {
  const db = fake({});
  for (const args of [{}, { item_name: "x" }, { item_name: "milk", quantity: 0 }, { item_name: "milk", quantity: "2" }]) {
    assert((await result(await call(db, tool("add_shopping_item", args)))).isError);
  }
  assertEquals(db.calls.filter((c) => c.fn === "zad_commit_intent").length, 0);
  const refused = fake({}, { zad_commit_intent: { ok: false, reason: "name_invalid" } });
  const r = await result(await call(refused, tool("add_shopping_item", { item_name: "milk" })));
  assert(r.isError && r.text.includes("name_invalid"));
});

Deno.test("medical appointments are counted, not described, and only the caller's own are read", async () => {
  const db = fake({
    zad_appointments: [
      { title: "Car service", kind: "errand", starts_at: "2026-12-21T09:00:00Z" },
      { title: "Cardiologist", kind: "medical", starts_at: "2026-12-22T09:00:00Z" },
    ],
  });
  const r = await result(await call(db, tool("get_upcoming_appointments")));
  assert(!r.text.includes("Cardiologist"));
  assertEquals(JSON.parse(r.text), {
    appointments: [{ title: "Car service", starts_at: "2026-12-21T09:00:00Z" }],
    private_medical_count: 1,
  });
  assert(db.filters.includes("zad_appointments.eq(user_id,u1)"));
});

Deno.test("offers come with the disclosure and never show what we earn", async () => {
  const deal = {
    source: "dcm_offer", external_id: "1", country_code: "SA", store: "Noon", title: "10% off", code: "Z10", category: null,
    click_url: "https://track.example/x", logo_url: null, payout_percent: 7, is_trending: false, valid_until: null,
  };
  const db = fake({ zad_users: [{ country: "SA", ui_language: "en" }], zad_coupons: [deal, { ...deal, store: "Other", external_id: "2" }] });
  const r = JSON.parse((await result(await call(db, tool("find_offers", { store: "noon" }), { ZAD_MCP_OFFERS: "1" }))).text);
  assertEquals(r.offers, [{ store: "Noon", title: "10% off", code: "Z10", url: "https://track.example/x", valid_until: null }]);
  assert(r.disclosure.startsWith("Affiliate disclosure"));
});
