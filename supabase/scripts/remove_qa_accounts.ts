// Removes throwaway family-exam accounts whose passwords are lost, the way the product removes an account: a pending row in
// zad_account_deletions, and the daily purge (zad_purge_due_accounts) does the rest. Dry run unless QA_APPLY=yes.
// Prints counts only, never addresses.
//   SMOKE_SUPABASE_URL=… SMOKE_SERVICE_KEY=… [QA_APPLY=yes] deno run --allow-net --allow-env supabase/scripts/remove_qa_accounts.ts

const QA_EMAIL = /^qa-dream-[a-z]+-[0-9a-f]{6}@zad-qa\.invalid$/;
const DAY_MS = 24 * 3600_000;

export interface Account {
  id: string;
  email?: string | null;
  created_at: string;
}
export interface Membership {
  family_id: string;
  user_id: string | null;
}

const isQa = (u: Account) => QA_EMAIL.test(u.email ?? "");

/** The accounts that may go: a matching address, older than a day, and nobody but matching addresses in their families. */
export function removable(users: readonly Account[], members: readonly Membership[], now = Date.now()) {
  const qa = new Set(users.filter(isQa).map((u) => u.id));
  const mixed = new Set(members.filter((m) => !m.user_id || !qa.has(m.user_id)).map((m) => m.family_id));
  const held = new Set(members.filter((m) => mixed.has(m.family_id)).map((m) => m.user_id));
  const old = users.filter((u) => isQa(u) && now - Date.parse(u.created_at) > DAY_MS);
  return {
    ids: old.filter((u) => !held.has(u.id)).map((u) => u.id),
    matching: qa.size,
    tooNew: qa.size - old.length,
    sharedFamily: old.filter((u) => held.has(u.id)).length,
  };
}

async function main(url: string, key: string, apply: boolean) {
  async function call<T>(path: string, init: RequestInit = {}): Promise<T> {
    const res = await fetch(url + path, {
      ...init,
      headers: { apikey: key, authorization: `Bearer ${key}`, "content-type": "application/json", ...init.headers },
    });
    const body = await res.text();
    // The body can quote a row, so only the status is printed.
    if (!res.ok) throw new Error(`${init.method ?? "GET"} ${path.split("?")[0]} answered ${res.status}`);
    return (body ? JSON.parse(body) : null) as T;
  }
  const inList = (column: string, ids: readonly string[]) => `${column}=in.(${ids.join(",")})`;

  const users: Account[] = [];
  for (let page = 1;; page++) {
    const batch = (await call<{ users: Account[] }>(`/auth/v1/admin/users?page=${page}&per_page=200`)).users;
    users.push(...batch);
    if (batch.length < 200) break;
  }
  const members: Membership[] = [];
  const qa = users.filter(isQa).map((u) => u.id);
  for (let i = 0; i < qa.length; i += 100) {
    const mine = await call<Membership[]>(`/rest/v1/family_members?select=family_id&${inList("user_id", qa.slice(i, i + 100))}`);
    const families = [...new Set(mine.map((m) => m.family_id).filter(Boolean))];
    if (families.length) {
      members.push(...await call<Membership[]>(`/rest/v1/family_members?select=family_id,user_id&${inList("family_id", families)}`));
    }
  }
  const found = removable(users, members);
  console.log(
    `qa-dream accounts: ${found.matching}; kept as newer than a day: ${found.tooNew}; ` +
      `skipped, family has other members: ${found.sharedFamily}; removable: ${found.ids.length}`,
  );
  if (!apply) return console.log("dry run: nothing written (QA_APPLY=yes to write)");
  let queued = 0;
  for (let i = 0; i < found.ids.length; i += 100) {
    // An account that already has a row (pending, cancelled or purged) is left as it is.
    const rows = await call<unknown[]>("/rest/v1/zad_account_deletions?on_conflict=user_id", {
      method: "POST",
      headers: { prefer: "resolution=ignore-duplicates,return=representation" },
      body: JSON.stringify(found.ids.slice(i, i + 100).map((user_id) => ({ user_id, status: "pending", purge_at: new Date().toISOString() }))),
    });
    queued += rows.length;
  }
  console.log(`queued for the daily purge: ${queued}; already had a row: ${found.ids.length - queued}`);
}

if (import.meta.main) {
  const url = (Deno.env.get("SMOKE_SUPABASE_URL") ?? "").replace(/\/+$/, "");
  const key = Deno.env.get("SMOKE_SERVICE_KEY") ?? "";
  if (!url || !key) {
    console.error("SMOKE_SUPABASE_URL and SMOKE_SERVICE_KEY are required");
    Deno.exit(2);
  }
  await main(url, key, Deno.env.get("QA_APPLY") === "yes");
}
