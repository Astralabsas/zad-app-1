import { assert, assertEquals } from "jsr:@std/assert@1";
import { createInviteCardHandler, type InviteCardHandlerDeps, type InviteRpcClient } from "./index.ts";

const TRIP_ID = "11111111-2222-3333-4444-555555555555";

function makeEnv(overrides: Record<string, string | undefined> = {}): (k: string) => string | undefined {
  const base: Record<string, string | undefined> = {
    ZAD_VALUE_INVITE: "1",
    SUPABASE_URL: "https://example.supabase.co",
    SUPABASE_SERVICE_ROLE_KEY: "service-role-secret",
    ...overrides,
  };
  return (k: string) => base[k];
}

function makeReq(
  method: string,
  opts: {
    query?: string;
    body?: unknown;
    ip?: string;
    headers?: Record<string, string>;
  } = {},
): Request {
  const url = `https://example.supabase.co/functions/v1/zad-invite-card${opts.query ?? ""}`;
  const headers = new Headers({
    "x-forwarded-for": opts.ip ?? "203.0.113.10",
    ...opts.headers,
  });
  if (method === "POST" && opts.body !== undefined) {
    headers.set("Content-Type", "application/json");
  }
  return new Request(url, {
    method,
    headers,
    body: method === "POST" && opts.body !== undefined
      ? (typeof opts.body === "string" ? opts.body : JSON.stringify(opts.body))
      : undefined,
  });
}

Deno.test("feature flag OFF (default) returns 404 feature_disabled cleanly", async () => {
  const handler = createInviteCardHandler({
    envGet: makeEnv({ ZAD_VALUE_INVITE: undefined }),
  });
  const res = await handler(makeReq("GET", { query: "?code=ABCD1234" }));
  assertEquals(res.status, 404);
  assertEquals(await res.json(), { ok: false, error: "feature_disabled" });

  const offHandler = createInviteCardHandler({
    envGet: makeEnv({ ZAD_VALUE_INVITE: "0" }),
  });
  const postRes = await offHandler(makeReq("POST", { body: { code: "ABCD1234" } }));
  assertEquals(postRes.status, 404);
  assertEquals(await postRes.json(), { ok: false, error: "feature_disabled" });
});

Deno.test("OPTIONS returns CORS ok and unsupported methods return 405", async () => {
  const handler = createInviteCardHandler({ envGet: makeEnv() });
  const opt = await handler(makeReq("OPTIONS"));
  assertEquals(opt.status, 200);
  assertEquals(opt.headers.get("Access-Control-Allow-Origin"), "*");

  const del = await handler(makeReq("DELETE"));
  assertEquals(del.status, 405);
  assertEquals(await del.json(), { ok: false, error: "method_not_allowed" });
});

Deno.test("GET preview calls zad_invite_card_preview with uppercase code and strips unsafe fields", async () => {
  const rpcCalls: Array<{ fn: string; params: Record<string, unknown> }> = [];
  const logs: Array<{ level: string; event: string; payload: Record<string, unknown> }> = [];

  const rpcClient: InviteRpcClient = {
    rpc(fn, params) {
      rpcCalls.push({ fn, params });
      return Promise.resolve({
        data: {
          ok: true,
          inviter_alias: "أبو عمر",
          staff_role: "driver",
          staff_label: "علي",
          expires_at: "2026-12-25T10:00:00Z",
          family_id: "should-never-leak",
          balance: 99999,
          phone: "+201000000000",
          trip: {
            id: TRIP_ID,
            title: "توصيل المدرسة",
            place: "مدرسة النور",
            at: "2026-12-19T07:30:00Z",
            status: "pending",
            response_status: "pending",
            family_id: "leak",
          },
          trips: [
            {
              id: TRIP_ID,
              title: "توصيل المدرسة",
              place: "مدرسة النور",
              at: "2026-12-19T07:30:00Z",
              status: "pending",
              response_status: "pending",
            },
          ],
        },
        error: null,
      });
    },
  };

  const handler = createInviteCardHandler({
    envGet: makeEnv(),
    createRpcClient: () => rpcClient,
    log: (level, event, payload) => logs.push({ level, event, payload }),
  });

  const res = await handler(makeReq("GET", { query: "?code=ab12cd34" }));
  assertEquals(res.status, 200);
  assertEquals(rpcCalls, [{ fn: "zad_invite_card_preview", params: { p_code: "AB12CD34" } }]);

  const body = await res.json();
  assertEquals(body.ok, true);
  assertEquals(body.inviter_alias, "أبو عمر");
  assertEquals(body.staff_role, "driver");
  assertEquals(body.staff_label, "علي");
  assertEquals(body.trip.id, TRIP_ID);
  assertEquals(body.trip.title, "توصيل المدرسة");
  assert(!("family_id" in body));
  assert(!("balance" in body));
  assert(!("phone" in body));
  assert(!("family_id" in body.trip));
  assertEquals(logs.length, 1);
});

Deno.test("POST approve and decline call zad_invite_card_respond and validate inputs", async () => {
  const rpcCalls: Array<{ fn: string; params: Record<string, unknown> }> = [];
  const rpcClient: InviteRpcClient = {
    rpc(fn, params) {
      rpcCalls.push({ fn, params });
      if (params.p_action === "approve") {
        return Promise.resolve({
          data: {
            ok: true,
            trip_id: params.p_trip_id,
            action: "approve",
            status: "pending",
            response_status: "approved",
          },
          error: null,
        });
      }
      return Promise.resolve({
        data: {
          ok: true,
          trip_id: params.p_trip_id,
          action: "decline",
          status: "cancelled",
          response_status: "declined",
        },
        error: null,
      });
    },
  };

  const handler = createInviteCardHandler({
    envGet: makeEnv(),
    createRpcClient: () => rpcClient,
  });

  const badCode = await handler(makeReq("POST", { body: { action: "preview", code: "bad code!" } }));
  assertEquals(badCode.status, 400);
  assertEquals(await badCode.json(), { ok: false, error: "invalid_code" });

  const badTrip = await handler(makeReq("POST", {
    body: { action: "approve", code: "ABCD1234", trip_id: "not-a-uuid" },
  }));
  assertEquals(badTrip.status, 400);
  assertEquals(await badTrip.json(), { ok: false, error: "invalid_trip_id" });

  const badAction = await handler(makeReq("POST", {
    body: { action: "delete", code: "ABCD1234", trip_id: TRIP_ID },
  }));
  assertEquals(badAction.status, 400);
  assertEquals(await badAction.json(), { ok: false, error: "invalid_action" });

  const approve = await handler(makeReq("POST", {
    body: { action: "approve", code: "abcd1234", trip_id: TRIP_ID },
  }));
  assertEquals(approve.status, 200);
  assertEquals(await approve.json(), {
    ok: true,
    trip_id: TRIP_ID,
    action: "approve",
    status: "pending",
    response_status: "approved",
  });

  const decline = await handler(makeReq("POST", {
    body: { action: "decline", code: "abcd1234", trip_id: TRIP_ID },
  }));
  assertEquals(decline.status, 200);
  assertEquals(await decline.json(), {
    ok: true,
    trip_id: TRIP_ID,
    action: "decline",
    status: "cancelled",
    response_status: "declined",
  });

  assertEquals(rpcCalls, [
    { fn: "zad_invite_card_respond", params: { p_code: "ABCD1234", p_trip_id: TRIP_ID, p_action: "approve" } },
    { fn: "zad_invite_card_respond", params: { p_code: "ABCD1234", p_trip_id: TRIP_ID, p_action: "decline" } },
  ]);
});

Deno.test("rate limits repeated bad_code brute-force attempts and resets after window", async () => {
  let clock = 1_000_000;
  const rpcClient: InviteRpcClient = {
    rpc() {
      return Promise.resolve({ data: { ok: false, reason: "bad_code" }, error: null });
    },
  };

  const deps: InviteCardHandlerDeps = {
    envGet: makeEnv(),
    createRpcClient: () => rpcClient,
    now: () => clock,
    rateLimit: { windowMs: 60_000, maxRequests: 10, maxFailures: 3 },
  };
  const handler = createInviteCardHandler(deps);

  for (let i = 0; i < 3; i++) {
    const r = await handler(makeReq("POST", {
      ip: "198.51.100.5",
      body: { code: `GUESS00${i}` },
    }));
    assertEquals(r.status, 404);
  }

  // 4th attempt is blocked at 429 before hitting RPC.
  const limited = await handler(makeReq("POST", {
    ip: "198.51.100.5",
    body: { code: "GUESS999" },
  }));
  assertEquals(limited.status, 429);
  assertEquals(limited.headers.get("Retry-After"), "60");
  const limitedBody = await limited.json();
  assertEquals(limitedBody.error, "rate_limited");

  // Different IP is unaffected.
  const otherIp = await handler(makeReq("POST", {
    ip: "198.51.100.99",
    body: { code: "GUESS001" },
  }));
  assertEquals(otherIp.status, 404);

  // After window expires, first IP can try again.
  clock += 60_001;
  const afterWindow = await handler(makeReq("POST", {
    ip: "198.51.100.5",
    body: { code: "GUESS001" },
  }));
  assertEquals(afterWindow.status, 404);
});

Deno.test("rate limits total request flood even on valid previews", async () => {
  const rpcClient: InviteRpcClient = {
    rpc() {
      return Promise.resolve({
        data: { ok: true, inviter_alias: "أحمد", staff_role: "driver", trips: [] },
        error: null,
      });
    },
  };

  const handler = createInviteCardHandler({
    envGet: makeEnv(),
    createRpcClient: () => rpcClient,
    now: () => 5000,
    rateLimit: { windowMs: 30_000, maxRequests: 2, maxFailures: 10 },
  });

  assertEquals((await handler(makeReq("GET", { query: "?code=VALID123" }))).status, 200);
  assertEquals((await handler(makeReq("GET", { query: "?code=VALID123" }))).status, 200);
  const third = await handler(makeReq("GET", { query: "?code=VALID123" }));
  assertEquals(third.status, 429);
  assertEquals(third.headers.get("Retry-After"), "30");
});

Deno.test("default logger masks raw invite code and redacts oversized error messages", async () => {
  const captured: string[] = [];
  const origLog = console.log;
  const origErr = console.error;
  console.log = (...args: unknown[]) => captured.push(args.map(String).join(" "));
  console.error = (...args: unknown[]) => captured.push(args.map(String).join(" "));

  try {
    const handler = createInviteCardHandler({
      envGet: makeEnv(),
      createRpcClient: () => ({
        rpc() {
          return Promise.resolve({
            data: null,
            error: { message: "x".repeat(700) },
          });
        },
      }),
    });

    const res = await handler(makeReq("GET", { query: "?code=SECRET9988" }));
    assertEquals(res.status, 500);
    assertEquals(captured.length, 1);
    assert(!captured[0].includes("SECRET9988"), "invite code must never appear in logs");
    assert(captured[0].includes("[redacted 700 chars]"), "long error strings must be redacted");
  } finally {
    console.log = origLog;
    console.error = origErr;
  }
});
