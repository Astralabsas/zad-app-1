// Post-deploy live smoke test, run against production with an isolated throwaway user.
//
// NEVER runs unless all four env vars are given explicitly. With any missing it prints usage and exits 2
// before touching the network.
//
//   SMOKE_SUPABASE_URL=https://<ref>.supabase.co \
//   SMOKE_ANON_KEY=... SMOKE_SERVICE_KEY=... SMOKE_CONFIRM=yes \
//   deno run --allow-net --allow-env supabase/scripts/live_smoke.ts
//
// Steps print PASS / FAIL / SKIPPED. Exit 0 when there is no FAIL, 1 otherwise, 2 for bad usage.
//
// Cleanup: the user's rows are deleted from the tables zad_purge_due_accounts clears (that function is NOT
// used: it purges every due account in the project, not just ours), then auth.admin.deleteUser, then the
// zad_trash copies the delete triggers made. zad_deletion_audit keeps only ids/timestamps by design
// (no amounts or text) and is left alone.

const USAGE = `Usage: deno run --allow-net --allow-env supabase/scripts/live_smoke.ts
Required env (all four, explicit):
  SMOKE_SUPABASE_URL   https://<ref>.supabase.co
  SMOKE_ANON_KEY       anon/publishable key
  SMOKE_SERVICE_KEY    server key (create/delete the throwaway user)
  SMOKE_RETIRED_KEY    optional: an old-style server key, which the data API must refuse
  SMOKE_CONFIRM=yes    acknowledges this writes to the project and deletes its own test user`;

const env = (k: string) => Deno.env.get(k) ?? "";
const URL_ = env("SMOKE_SUPABASE_URL").replace(/\/+$/, "");
const ANON = env("SMOKE_ANON_KEY");
const SERVICE = env("SMOKE_SERVICE_KEY");
const RETIRED = env("SMOKE_RETIRED_KEY");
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
  ["zad_appointments", "user_id"],
  ["zad_purchase_intents", "user_id"],
  ["zad_family_join_attempts", "user_id"],
  ["zad_health_daily", "user_id"],
  ["chat_messages", "sender_id"],
  ["zad_users", "id"],
];

async function main(): Promise<{ uid: string | null }> {
  let uid: string | null = null;
  const email = `smoke+${crypto.randomUUID().replaceAll("-", "").slice(0, 12)}@example.invalid`;
  const password = `Sm0ke-${crypto.randomUUID()}`;

  // 0. an old-style server key opens nothing
  {
    const step = "0 an old-style server key is refused";
    if (!RETIRED) skip(step, "SMOKE_RETIRED_KEY not given");
    else {
      const r = await call("/rest/v1/zad_users?select=id&limit=1", RETIRED, RETIRED);
      if (r.status === 401) pass(step);
      else fail(step, `status ${r.status}`);
    }
  }

  // 1. create the throwaway user through the admin API
  {
    const step = "1 create user (admin API)";
    const r = await admin("/auth/v1/admin/users", {
      body: { email, password, email_confirm: true, user_metadata: { smoke: true } },
    });
    uid = r.json?.id ?? null;
    if (r.status >= 300 || !uid) {
      fail(step, `status ${r.status} ${r.text.slice(0, 200)}`);
      return { uid };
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
      return { uid };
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

  // 3c. the same sentences a customer types on Telegram, answered without a model, then read back from the tables.
  // In order: the second changes the expense from step 2, and the third moves the reminder the first one made.
  const rows = async (table: string, select: string) =>
    ((await admin(`/rest/v1/${table}?user_id=eq.${uid}&select=${select}`)).json ?? []) as Json[];
  let firstHour = "";
  const said: Array<[string, string, () => Promise<string | null>]> = [
    ["فكرني بكره الساعة 10 الصبح أكلم البنك", "clock_reminder", async () => {
      const [a] = await rows("zad_appointments", "starts_at");
      firstHour = a?.starts_at ?? "";
      return a ? null : "no appointment row";
    }],
    ["خلي آخر مصروف 60", "edit_expense", async () => {
      const [t] = await rows("zad_transactions", "amount");
      return Number(t?.amount) === 60 ? null : `amount is ${t?.amount}`;
    }],
    ["غير ميعاد البنك الساعة 7 بالليل", "move_appointment", async () => {
      const [a] = await rows("zad_appointments", "starts_at");
      const moved = (Date.parse(a?.starts_at) - Date.parse(firstHour)) / 3_600_000;
      return moved === 9 ? null : `moved by ${moved} hours, not 9`;
    }],
    ["ناوي أشتري غسالة", "ask:intend", async () => (await rows("zad_purchase_intents", "item")).length === 1 ? null : "no intention row"],
    ["قول لمراتي إني هتأخر", "relay", () => Promise.resolve(null)],
  ];
  for (const [message, path, check] of said) {
    const step = `3c Telegram: ${path}`;
    const r = await call("/functions/v1/zad-brain", ANON, jwt, { body: { action: "agent_turn", message, source: "telegram" } });
    if (r.status !== 200 || r.json?.fast_path !== path) {
      fail(step, `status ${r.status} answered by ${r.json?.fast_path ?? "the model"}: ${String(r.json?.reply ?? r.text).slice(0, 160)}`);
      continue;
    }
    const wrong = await check();
    if (wrong) fail(step, wrong);
    else pass(step, String(r.json.reply).split("\n")[0].slice(0, 100));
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

  return { uid };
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

let uid: string | null = null;
try {
  ({ uid } = await main());
} catch (e) {
  fail("unexpected error", (e as Error).message);
} finally {
  try {
    await cleanup(uid);
  } catch (e) {
    fail("6 cleanup", `threw: ${(e as Error).message}`);
  }
}

console.log(`\n${fails === 0 ? "RESULT PASS" : `RESULT FAIL (${fails})`}; skipped: ${skipped.length}`);
Deno.exit(fails === 0 ? 0 : 1);
