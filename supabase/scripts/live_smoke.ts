// Post-deploy live smoke test, run against production with an isolated throwaway user.
//
// NEVER runs unless all four env vars are given explicitly. With any missing it prints usage and exits 2
// before touching the network.
//
//   SMOKE_SUPABASE_URL=https://<ref>.supabase.co \
//   SMOKE_ANON_KEY=... SMOKE_SERVICE_KEY=... SMOKE_CONFIRM=yes \
//   deno run --allow-net --allow-env supabase/scripts/live_smoke.ts
//
// The chat steps send what the app sends (zad_flutter/lib/shared/chat/data/agent_remote.dart). The account is
// on example.invalid, so the server treats it as a test account: free model keys, never the paid budget.
//
// Steps print PASS / FAIL / SKIPPED. Exit 0 when there is no FAIL, 1 otherwise, 2 for bad usage.
//
// Cleanup: the user's rows are deleted from the tables zad_purge_due_accounts clears (that function is NOT
// used: it purges every due account in the project, not just ours), then auth.admin.deleteUser, then the
// zad_trash copies the delete triggers made. zad_deletion_audit keeps only ids/timestamps by design
// (no amounts or text) and is left alone.

import { mentionsAmount } from "./live_smoke_match.ts";

const USAGE = `Usage: deno run --allow-net --allow-env supabase/scripts/live_smoke.ts
Required env (all four, explicit):
  SMOKE_SUPABASE_URL   https://<ref>.supabase.co
  SMOKE_ANON_KEY       anon/publishable key
  SMOKE_SERVICE_KEY    service role key (create/delete the throwaway user)
  SMOKE_CONFIRM=yes    acknowledges this writes to the project and deletes its own test user`;

const env = (k: string) => Deno.env.get(k) ?? "";
const URL_ = env("SMOKE_SUPABASE_URL").replace(/\/+$/, "");
const ANON = env("SMOKE_ANON_KEY");
const SERVICE = env("SMOKE_SERVICE_KEY");
if (!URL_ || !ANON || !SERVICE || env("SMOKE_CONFIRM") !== "yes") {
  console.error(USAGE);
  Deno.exit(2);
}

let fails = 0;
const skipped: string[] = [];
function pass(step: string, note = "") {
  console.log(`PASS    ${step}${note ? ` - ${note}` : ""}`);
}
function fail(step: string, why: string) {
  fails++;
  console.log(`FAIL    ${step} - ${why}`);
}
function skip(step: string, why: string) {
  skipped.push(`${step}: ${why}`);
  console.log(`SKIPPED ${step} - ${why}`);
}

// deno-lint-ignore no-explicit-any
type Json = any;

async function call(
  path: string,
  key: string,
  bearer: string,
  init: { method?: string; body?: unknown; headers?: Record<string, string> } = {},
): Promise<{ status: number; json: Json; text: string; type: string }> {
  const res = await fetch(`${URL_}${path}`, {
    method: init.method ?? (init.body !== undefined ? "POST" : "GET"),
    headers: {
      apikey: key,
      Authorization: `Bearer ${bearer}`,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
    body: init.body !== undefined ? JSON.stringify(init.body) : undefined,
  });
  const text = await res.text();
  let json: Json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch { /* not json */ }
  return { status: res.status, json, text, type: res.headers.get("content-type") ?? "" };
}

const admin = (path: string, init?: Parameters<typeof call>[3]) => call(path, SERVICE, SERVICE, init);

// Tables zad_purge_due_accounts clears by hand (no FK to auth.users), with the user column of each.
const OWNED: Array<[string, string]> = [
  ["zad_inventory", "user_id"],
  ["zad_transactions", "user_id"],
  ["zad_subscriptions", "user_id"],
  ["zad_shopping_list", "user_id"],
  ["app_notifications", "user_id"],
  ["affiliate_clicks", "user_id"],
  ["affiliate_catalog_requests", "user_id"],
  ["family_members", "user_id"],
  ["zad_deal_reports", "user_id"],
  ["zad_family_join_attempts", "user_id"],
  ["zad_health_daily", "user_id"],
  ["chat_messages", "sender_id"],
  // written by a chat turn or the door, and also cleared by hand in zad_purge_account_data
  ["zad_user_budget", "user_id"],
  ["zad_energy_ledger", "user_id"],
  ["zad_bandit_state", "user_id"],
  ["zad_bandit_shown", "user_id"],
  ["zad_users", "id"],
];

// One chat message, exactly as the app sends it (streamed; the final `done` frame is the reply).
async function chat(jwt: string, message: string): Promise<{ reply: string; error: string | null }> {
  try {
    const res = await fetch(`${URL_}/functions/v1/zad-brain`, {
      method: "POST",
      headers: {
        apikey: ANON,
        Authorization: `Bearer ${jwt}`,
        "Content-Type": "application/json",
        Accept: "text/event-stream, application/json",
      },
      body: JSON.stringify({
        action: "agent_turn_stream",
        message,
        voice_mode: false,
        language: "ar",
        request_id: crypto.randomUUID(),
        history: [],
      }),
      signal: AbortSignal.timeout(90_000),
    });
    const text = await res.text();
    if (!res.ok) return { reply: "", error: `status ${res.status} ${text.slice(0, 200)}` };
    const json: Json = (res.headers.get("content-type") ?? "").includes("text/event-stream")
      ? text.split("\n").filter((l) => l.startsWith("data: ")).map((l) => JSON.parse(l.slice(6))).find((f) => f.done)
      : JSON.parse(text);
    if (!json || json.ok !== true) return { reply: "", error: `no usable reply: ${text.slice(-200)}` };
    return { reply: `${json.reply ?? ""}`, error: null };
  } catch (e) {
    return { reply: "", error: (e as Error).message };
  }
}

// Set the moment the user exists, so cleanup runs even if a later step throws.
let uid: string | null = null;
let chatted = false;

async function main(): Promise<void> {
  const email = `smoke+${crypto.randomUUID().replaceAll("-", "").slice(0, 12)}@example.invalid`;
  const password = `Sm0ke-${crypto.randomUUID()}`;

  // 1. create the throwaway user through the admin API
  {
    const step = "1 create user (admin API)";
    const r = await admin("/auth/v1/admin/users", {
      body: { email, password, email_confirm: true, user_metadata: { smoke: true } },
    });
    uid = r.json?.id ?? null;
    if (r.status >= 300 || !uid) {
      fail(step, `status ${r.status} ${r.text.slice(0, 200)}`);
      return;
    }
    pass(step, email);
  }

  // sign in as that user (password grant) to get a real user JWT for the authenticated RPCs
  let jwt = "";
  {
    const step = "1b sign in as test user";
    const r = await call("/auth/v1/token?grant_type=password", ANON, ANON, { body: { email, password } });
    jwt = r.json?.access_token ?? "";
    if (!jwt) {
      fail(step, `status ${r.status} ${r.text.slice(0, 200)}`);
      return;
    }
    pass(step);
  }
  const rpc = (fn: string, body: Json = {}) => call(`/rest/v1/rpc/${fn}`, ANON, jwt, { body });

  // 2. money.logged through the door, then it must show up in zad_view_money
  {
    const step = "2 money.logged -> zad_view_money";
    const amount = 100;
    const before = await rpc("zad_view_money");
    const spentBefore = Number(before.json?.numbers?.spent?.value);
    if (before.status !== 200 || before.json?.ok !== true || !Number.isFinite(spentBefore)) {
      fail(step, `view before: status ${before.status} ${before.text.slice(0, 200)}`);
    } else {
      const eventId = `smoke-${crypto.randomUUID()}`;
      const payload = { amount, title: "smoke test", txn_kind: "expense", wallet: "cash" };
      const c = await rpc("zad_commit_my_intent", {
        p_kind: "money.logged",
        p_client_event_id: eventId,
        p_payload: payload,
      });
      if (c.status !== 200 || c.json?.ok !== true) {
        fail(step, `commit: status ${c.status} ${c.text.slice(0, 200)}`);
      } else {
        const rowId = c.json?.row_id ?? c.json?.payload?.row_id;
        const after = await rpc("zad_view_money");
        const spentAfter = Number(after.json?.numbers?.spent?.value);
        const row = await admin(`/rest/v1/zad_transactions?user_id=eq.${uid}&select=id,amount,title`);
        const rowOk = Array.isArray(row.json) &&
          row.json.some((x: Json) => Number(x.amount) === amount && (!rowId || x.id === rowId));
        if (after.json?.ok !== true || !Number.isFinite(spentAfter)) {
          fail(step, `view after: ${after.text.slice(0, 200)}`);
        } else if (!rowOk) {
          fail(step, `committed ok but row not in zad_transactions: ${row.text.slice(0, 200)}`);
        } else if (spentAfter < spentBefore + amount - 0.01) {
          fail(step, `row exists but view spent did not grow by ${amount} (${spentBefore} -> ${spentAfter})`);
        } else {
          // replaying the same client_event_id must not double-write
          const again = await rpc("zad_commit_my_intent", {
            p_kind: "money.logged",
            p_client_event_id: eventId,
            p_payload: payload,
          });
          const rows = await admin(`/rest/v1/zad_transactions?user_id=eq.${uid}&select=id`);
          if (again.json?.duplicate !== true || !Array.isArray(rows.json) || rows.json.length !== 1) {
            fail(step, `replay not idempotent: duplicate=${again.json?.duplicate} rows=${rows.json?.length}`);
          } else {
            pass(step, `spent ${spentBefore} -> ${spentAfter}, replay is a duplicate`);
          }
        }
      }
    }
  }

  // 3. the three read views must answer ok:true
  for (const fn of ["zad_view_home", "zad_view_house", "zad_view_family_roster"]) {
    const step = `3 ${fn}`;
    const r = await rpc(fn);
    if (r.status === 200 && r.json?.ok === true) pass(step);
    else fail(step, `status ${r.status} ok=${r.json?.ok} reason=${r.json?.reason ?? ""} ${r.json ? "" : r.text.slice(0, 200)}`);
  }

  // 3b. what the screens ask the brain for. The app's library reads a reply only when it is labelled JSON, so the
  // label is part of the check: for weeks these answered 200 and every screen was empty.
  const reads: Array<[string, string]> = [
    ["home_deals", "cards"],
    ["shein_picks", "ok"],
    ["shopping_allergy_flags", "flags"],
    ["emergency_card_data", "card"],
    ["rescue_plan", "rescue_plan"],
  ];
  await Promise.all(reads.map(async ([action, key]) => {
    const step = `3b screen reads ${action}`;
    const r = await call("/functions/v1/zad-brain", ANON, jwt, { body: { action } });
    if (r.status !== 200) fail(step, `status ${r.status}`);
    else if (!r.type.startsWith("application/json")) fail(step, `labelled "${r.type}", the app cannot read it`);
    else if (!r.json || !(key in r.json)) fail(step, `no "${key}" in the reply`);
    else pass(step);
  }));

  const spentNow = async () => Number((await rpc("zad_view_money")).json?.numbers?.spent?.value);

  // 3c. a write through the chat. Never retried: a second send could write twice.
  {
    const step = "3c chat write -> zad_transactions";
    const amount = 737;
    const before = await spentNow();
    chatted = true;
    const { reply, error } = await chat(jwt, `سجل مصروف ${amount} جنيه قهوة`);
    const rows = await admin(`/rest/v1/zad_transactions?user_id=eq.${uid}&amount=eq.${amount}&select=id`);
    const after = await spentNow();
    if (error) fail(step, error);
    else if (!Array.isArray(rows.json) || rows.json.length === 0) {
      fail(step, `no row of ${amount}; the reply was: ${reply.slice(0, 200)}`);
    } else if (!(after >= before + amount - 0.01)) {
      fail(step, `row exists but view spent did not grow by ${amount} (${before} -> ${after})`);
    } else pass(step, `spent ${before} -> ${after}`);
  }

  // 3d. a read through the chat: the reply must carry the true total.
  {
    const step = "3d chat read -> true total";
    const total = await spentNow();
    let why = "";
    for (let attempt = 0; attempt < 2; attempt++) {
      const { reply, error } = await chat(jwt, "صرفت كام الشهر ده؟");
      why = error ?? (Number.isFinite(total) && mentionsAmount(reply, total) ? "" : `expected ${total}, got: ${reply.slice(0, 200)}`);
      if (!why) break;
    }
    if (why) fail(step, why);
    else pass(step, `the reply says ${total}`);
  }

  // 4. forecasts: read-only call on the service role; the digest is not safely callable
  {
    const step = "4a forecasts (zad_forecast_band_weekly, service role, read-only)";
    const r = await admin("/rest/v1/rpc/zad_forecast_band_weekly", { body: { p_user: uid } });
    if (r.status === 200) pass(step, `fresh user -> ${r.text.slice(0, 80)}`);
    else fail(step, `status ${r.status} ${r.text.slice(0, 200)}`);
  }
  skip(
    "4b run_family_digest",
    "zad-brain action run_family_digest needs the ZAD-PROACTIVE-CRON-SECRET and runs over every family and sends real messages; no read-only mode",
  );

  // 5. quota exhaustion / ad credit
  skip(
    "5 ad-credit grant by receipt",
    "SSV signed by Google: admob-ssv verifies the callback signature against Google's keys and only then calls zad_ad_reward_grant (service role); the receipt cannot be forged or simulated here",
  );
}

async function cleanup(uid: string | null) {
  if (!uid) {
    skip("6 cleanup", "no user was created");
    return;
  }
  const step = "6 cleanup";
  const problems: string[] = [];
  // owned rows first (while the auth user still exists, like the app would)
  for (const [table, col] of OWNED.filter(([t]) => t !== "zad_users")) {
    const r = await admin(`/rest/v1/${table}?${col}=eq.${uid}`, { method: "DELETE" });
    if (r.status >= 300) problems.push(`delete ${table}: ${r.status} ${r.text.slice(0, 120)}`);
  }
  const del = await admin(`/auth/v1/admin/users/${uid}`, { method: "DELETE" });
  if (del.status >= 300) problems.push(`auth delete: ${del.status} ${del.text.slice(0, 120)}`);
  // zad_users (cascade or not) and the zad_trash copies the delete triggers wrote
  for (const [table, col] of [["zad_users", "id"], ["zad_trash", "user_id"]] as Array<[string, string]>) {
    const r = await admin(`/rest/v1/${table}?${col}=eq.${uid}`, { method: "DELETE" });
    if (r.status >= 300) problems.push(`delete ${table}: ${r.status} ${r.text.slice(0, 120)}`);
  }

  // verify by reading that everything is gone
  const left: string[] = [];
  for (const [table, col] of [...OWNED, ["zad_trash", "user_id"]] as Array<[string, string]>) {
    const r = await admin(`/rest/v1/${table}?${col}=eq.${uid}&select=${col}`);
    if (r.status >= 300) problems.push(`verify ${table}: ${r.status} ${r.text.slice(0, 120)}`);
    else if (Array.isArray(r.json) && r.json.length > 0) left.push(table);
  }
  const au = await admin(`/auth/v1/admin/users/${uid}`);
  if (au.status !== 404) left.push("auth.users");
  if (left.length || problems.length) {
    fail(step, `left behind: [${left.join(", ")}] problems: ${problems.join(" | ")} (user ${uid})`);
  } else {
    pass(step, "all rows gone, auth user gone");
  }
}

try {
  await main();
} catch (e) {
  fail("unexpected error", (e as Error).message);
} finally {
  try {
    // A chat turn keeps writing after it answers (shared history, learned facts): let it finish first.
    if (chatted) await new Promise((r) => setTimeout(r, 15_000));
    await cleanup(uid);
  } catch (e) {
    fail("6 cleanup", `threw: ${(e as Error).message}`);
  }
}

console.log(`\n${fails === 0 ? "RESULT PASS" : `RESULT FAIL (${fails})`}; skipped: ${skipped.length}`);
Deno.exit(fails === 0 ? 0 : 1);
