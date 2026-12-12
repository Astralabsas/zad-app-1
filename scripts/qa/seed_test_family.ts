// Seeds test families on the real backend through the public API only:
// anon key + each user's own JWT. No service-role key, no SQL.
//   deno run -A scripts/qa/seed_test_family.ts --family sa [--dry-run]
//   deno run -A scripts/qa/seed_test_family.ts --all
// Env: SUPABASE_URL, SUPABASE_ANON_KEY. Passwords live in zad_flutter/build/qa_family.json.
import { FAMILIES, type Family, type Member } from "./families.ts";

const args = Deno.args;
const DRY = args.includes("--dry-run");
const ALL = args.includes("--all");
const only = args.includes("--family") ? args[args.indexOf("--family") + 1] : null;
const URL_ = Deno.env.get("SUPABASE_URL") ?? "https://auuftqncrjsnyylolhbu.supabase.co";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const STATE = new URL("../../zad_flutter/build/qa_family.json", import.meta.url).pathname;
const STAMP = "20261212";
const OWNER_ID_PREFIX = "fb9bd2ac";

type Res = { ok?: boolean; reason?: string; duplicate?: boolean; [k: string]: unknown };
const refusals: { family: string; step: string; reason: string }[] = [];
const counts: Record<string, Record<string, number>> = {};

function bump(fam: string, what: string, n = 1) {
  (counts[fam] ??= {})[what] = (counts[fam][what] ?? 0) + n;
}
function refuse(fam: string, step: string, reason: string) {
  refusals.push({ family: fam, step, reason });
}

// ---- state (passwords) ----
type State = { passwords: Record<string, string> };
function loadState(): State {
  try { return JSON.parse(Deno.readTextFileSync(STATE)); } catch { return { passwords: {} }; }
}
function saveState(s: State) {
  Deno.mkdirSync(STATE.replace(/\/[^/]+$/, ""), { recursive: true });
  Deno.writeTextFileSync(STATE, JSON.stringify(s, null, 2));
  Deno.chmodSync(STATE, 0o600);
}
function newPassword(): string {
  const b = crypto.getRandomValues(new Uint8Array(18));
  return "Zq" + btoa(String.fromCharCode(...b)).replace(/[+/=]/g, "x") + "9!";
}

// ---- deterministic ids ----
async function uuidFor(seed: string): Promise<string> {
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(seed))).slice(0, 16);
  h[6] = (h[6] & 0x0f) | 0x40; h[8] = (h[8] & 0x3f) | 0x80;
  const x = [...h].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `${x.slice(0, 8)}-${x.slice(8, 12)}-${x.slice(12, 16)}-${x.slice(16, 20)}-${x.slice(20)}`;
}

// ---- http ----
type User = { email: string; id: string; token: string };
async function call(path: string, init: RequestInit & { token?: string } = {}) {
  const r = await fetch(URL_ + path, {
    ...init,
    headers: {
      apikey: ANON, "Content-Type": "application/json",
      Authorization: `Bearer ${init.token ?? ANON}`,
      Prefer: "return=representation",
      ...(init.headers ?? {}),
    },
  });
  const text = await r.text();
  let body: any = null;
  try { body = text ? JSON.parse(text) : null; } catch { body = { raw: text.slice(0, 200) }; }
  return { status: r.status, body };
}
const rpc = (u: User, fn: string, params: unknown) =>
  call(`/rest/v1/rpc/${fn}`, { method: "POST", token: u.token, body: JSON.stringify(params) });
const select = (u: User, table: string, q: string) => call(`/rest/v1/${table}?${q}`, { token: u.token });

function why(r: { status: number; body: any }): string {
  const b = r.body ?? {};
  return b.reason ?? b.message ?? b.msg ?? b.error_description ?? b.error ?? `http ${r.status}`;
}

async function door(fam: string, u: User, step: string, kind: string, eventId: string, payload: unknown, label: string) {
  const r = await rpc(u, "zad_commit_my_intent", { p_kind: kind, p_client_event_id: eventId, p_payload: payload, p_trace_id: "qa-seed" });
  const b: Res = r.body ?? {};
  if (r.status < 300 && b.ok === true) {
    bump(fam, b.duplicate ? `${label}:already` : `${label}:written`);
    return b;
  }
  refuse(fam, `${step} (${kind})`, why(r) + (b.detail ? ` ${JSON.stringify(b.detail)}` : ""));
  bump(fam, `${label}:refused`);
  return null;
}

async function direct(fam: string, u: User, step: string, table: string, row: Record<string, unknown>, label: string) {
  const r = await call(`/rest/v1/${table}?on_conflict=id`, {
    method: "POST", token: u.token, body: JSON.stringify(row),
    headers: { Prefer: "resolution=merge-duplicates,return=minimal" },
  });
  if (r.status < 300) { bump(fam, `${label}:upserted`); return true; }
  refuse(fam, `${step} (${table})`, why(r));
  bump(fam, `${label}:refused`);
  return false;
}

// ---- auth ----
async function signIn(email: string, pw: string) {
  return call("/auth/v1/token?grant_type=password", { method: "POST", body: JSON.stringify({ email, password: pw }) });
}
async function ensureUser(st: State, email: string): Promise<User | null> {
  if (!email.endsWith("@example.com")) throw new Error("refusing non-example.com account");
  let pw = st.passwords[email];
  if (pw) {
    const r = await signIn(email, pw);
    if (r.status === 200) return { email, id: r.body.user.id, token: r.body.access_token };
  }
  pw = pw ?? newPassword();
  st.passwords[email] = pw; saveState(st);
  const s = await call("/auth/v1/signup", { method: "POST", body: JSON.stringify({ email, password: pw }) });
  if (s.status >= 300) { refuse("auth", `signup ${email}`, why(s)); return null; }
  const r = await signIn(email, pw);
  if (r.status !== 200) { refuse("auth", `signin ${email}`, why(r)); return null; }
  if (String(r.body.user.id).startsWith(OWNER_ID_PREFIX)) throw new Error("owner account hit; abort");
  return { email, id: r.body.user.id, token: r.body.access_token };
}

// ---- helpers ----
function nextWeekday(weekday: number, hhmm: string, tz: string): string {
  const offs: Record<string, string> = { "Asia/Riyadh": "+03:00", "Asia/Dubai": "+04:00", "Asia/Kuwait": "+03:00", "Asia/Qatar": "+03:00", "Asia/Bahrain": "+03:00", "Asia/Muscat": "+04:00", "Africa/Cairo": "+02:00", "Europe/Istanbul": "+03:00" };
  const now = new Date();
  const d = new Date(now.getTime() + 3 * 3600_000);
  let add = (weekday - d.getUTCDay() + 7) % 7;
  if (add === 0) add = 7;
  d.setUTCDate(d.getUTCDate() + add);
  return new Date(`${d.toISOString().slice(0, 10)}T${hhmm}:00${offs[tz] ?? "+03:00"}`).toISOString();
}
const emailFor = (fam: string, role: string) => `zad.fam.${fam}.${role}.${STAMP}@example.com`;

// ---- plan (dry run) ----
function plan(f: Family) {
  console.log(`\n== ${f.code}: ${f.name} (${f.tz}) -- ${f.notes}`);
  for (const m of f.members) {
    const parts = [
      m.admin ? "creates family" : "joins by code", `market ${m.country}/${m.currency}`,
      m.asChild ? "set as child" : "", m.monthlyBudget ? `budget ${m.monthlyBudget}` : "",
      m.obligations?.length ? `${m.obligations.length} obligations` : "", m.txns?.length ? `${m.txns.length} txns` : "",
      m.pantry?.length ? `${m.pantry.length} pantry` : "", m.shopping?.length ? `${m.shopping.length} shopping` : "",
      m.medicines?.length ? `${m.medicines.length} medicines` : "", m.appts?.length ? `${m.appts.length} appts` : "",
      m.persons?.length ? `${m.persons.length} persons` : "", m.cars?.length ? `${m.cars.length} cars` : "",
      m.chores?.length ? `${m.chores.length} chores (assigned by admin)` : "", m.tastes?.length ? `${m.tastes.length} tastes` : "",
      m.allowanceFromAdmin ? `allowance ${m.allowanceFromAdmin} from admin` : "",
    ].filter(Boolean);
    console.log(`  ${emailFor(f.code, m.role)}: ${parts.join(", ")}`);
  }
}

// ---- seeding ----
async function seedMemberData(f: Family, m: Member, u: User) {
  const c = f.code;
  const key = (k: string) => `${c}:${m.role}:${k}`;
  await door(c, u, `${m.role} market`, "settings.market_set", key("market"), { currency: m.currency, country: m.country }, "market");
  if (m.monthlyBudget) await door(c, u, `${m.role} budget`, "money.limit_set", key(`limit:${m.monthlyBudget}`), { amount: m.monthlyBudget }, "budget");
  for (const o of m.obligations ?? []) {
    const id = await uuidFor(key("ob:" + o.key));
    const { key: _k, ...rest } = o;
    await door(c, u, `${m.role} obligation ${o.key}`, "obligation.added", key("ob:" + o.key), { item_id: id, ...rest, confirmed: true }, "obligation");
  }
  for (const t of m.txns ?? []) {
    const id = await uuidFor(key("tx:" + t.key));
    const { key: _k, ...rest } = t;
    await door(c, u, `${m.role} txn ${t.key}`, "money.logged", key("tx:" + t.key),
      { item_id: id, txn_kind: "expense", wallet: "card", ...rest }, "txn");
  }
  for (const p of m.pantry ?? []) {
    await door(c, u, `${m.role} pantry ${p.key}`, "inventory.added", key("inv:" + p.key),
      { item_id: await uuidFor(key("inv:" + p.key)), item_name: p.name, quantity: p.qty, unit: p.unit, category: p.category ?? "البقالة" }, "pantry");
  }
  for (const s of m.shopping ?? []) {
    await direct(c, u, `${m.role} shopping ${s.key}`, "zad_shopping_list", {
      id: await uuidFor(key("shop:" + s.key)), user_id: u.id, item_name: s.name, quantity: s.qty,
      estimated_price: s.price, is_purchased: false, priority: s.priority ?? "medium",
    }, "shopping");
  }
  for (const med of m.medicines ?? []) {
    await direct(c, u, `${m.role} medicine ${med.key}`, "zad_pharmacy_items", {
      id: await uuidFor(key("med:" + med.key)), user_id: u.id, name: med.name, dosage: med.dosage,
      dose_times: med.times, daily_dose_count: med.perDay, remaining_quantity: med.qty, unit: med.unit,
      is_recurring: true, ...(med.forPerson ? { for_person: med.forPerson } : {}),
    }, "medicine");
  }
  for (const a of m.appts ?? []) {
    await door(c, u, `${m.role} appt ${a.key}`, "appointment.added", key("ap:" + a.key), {
      item_id: await uuidFor(key("ap:" + a.key)), title: a.title, kind: a.kind,
      starts_at: nextWeekday(a.weekday, a.hhmm, f.tz), place_label: a.place, remind_minutes_before: 60,
      recurrence: "once", source: "app", for_person: a.forPerson,
    }, "appointment");
  }
  for (const p of m.persons ?? []) {
    const r = await rpc(u, "zad_commit_my_intent", { p_kind: "household.person_added", p_client_event_id: key("person:" + p.key), p_payload: { name: p.name, relation: p.relation, age: p.age }, p_trace_id: "qa-seed" });
    const b: Res = r.body ?? {};
    if (b.ok === true) bump(c, b.duplicate ? "person:already" : "person:written");
    else if (b.reason === "person_exists") bump(c, "person:already");
    else { refuse(c, `${m.role} person ${p.key} (household.person_added)`, why(r)); bump(c, "person:refused"); }
  }
  for (const car of m.cars ?? []) {
    await door(c, u, `${m.role} car`, "maintenance.added", key("car:" + car),
      { item_id: await uuidFor(key("car:" + car)), name: car, is_car: true, odometer_km: 62000 }, "car");
  }
  for (const t of m.tastes ?? []) {
    await door(c, u, `${m.role} taste ${t.item}`, "trait.taste_set", key("taste:" + t.item), { item: t.item, liked: t.liked }, "taste");
  }
}

async function seedFamily(st: State, f: Family) {
  const c = f.code;
  const users = new Map<string, User>();
  for (const m of f.members) {
    const u = await ensureUser(st, emailFor(c, m.role));
    if (!u) { console.log(`  ! no user for ${m.role}`); return; }
    users.set(m.role, u);
  }
  const adminM = f.members.find((m) => m.admin)!;
  const admin = users.get(adminM.role)!;

  // family
  let familyId: string | null = null, code: string | null = null;
  const mem = await select(admin, "family_members", `user_id=eq.${admin.id}&select=id,family_id`);
  if (Array.isArray(mem.body) && mem.body[0]) { familyId = mem.body[0].family_id; bump(c, "family:already"); }
  else {
    const r = await rpc(admin, "zad_create_family", { p_alias: adminM.role });
    if (r.body?.ok) { familyId = r.body.family_id; bump(c, "family:created"); }
    else refuse(c, "create family", why(r));
  }
  if (!familyId) return;
  const g = await select(admin, "family_groups", `id=eq.${familyId}&select=invite_code`);
  code = g.body?.[0]?.invite_code ?? null;
  if (!code) { refuse(c, "read invite code", "not readable by admin"); return; }

  for (const m of f.members) {
    if (m === adminM) continue;
    const u = users.get(m.role)!;
    const r = await rpc(u, "zad_join_family", { p_invite_code: code, p_alias: m.role });
    if (r.body?.ok) bump(c, r.body.already ? "join:already" : "join:joined");
    else { refuse(c, `${m.role} join`, why(r)); }
  }

  // roster as admin
  const roster = await select(admin, "family_members", `family_id=eq.${familyId}&select=id,user_id,role,member_kind,balance`);
  const byUser = new Map<string, any>((roster.body ?? []).map((x: any) => [x.user_id, x]));

  for (const m of f.members) {
    const u = users.get(m.role)!;
    await seedMemberData(f, m, u);
    const row = byUser.get(u.id);
    if (!row) continue;
    if (m.asChild) {
      if (row.role !== "child") {
        const r = await call(`/rest/v1/family_members?id=eq.${row.id}`, { method: "PATCH", token: admin.token, body: JSON.stringify({ role: "child" }) });
        if (r.status < 300) bump(c, "child:role_set"); else refuse(c, `${m.role} set role child (family_members update)`, why(r));
      } else bump(c, "child:role_already");
      const r2 = await rpc(admin, "zad_family_set_member_traits", { p_family: familyId, p_member: row.id, p_kind: "child", p_birth_year: m.birthYear });
      if (r2.body?.ok) bump(c, "child:traits_set"); else refuse(c, `${m.role} traits (zad_family_set_member_traits)`, why(r2));
    }
    if (m.chores?.length) {
      const have = await select(admin, "family_chores", `family_id=eq.${familyId}&assigned_to=eq.${row.id}&select=title`);
      const titles = new Set((have.body ?? []).map((x: any) => x.title));
      for (const ch of m.chores) {
        if (titles.has(ch.title)) { bump(c, "chore:already"); continue; }
        const r = await rpc(admin, "zad_family_chore_assign", { p_family: familyId, p_assignee_member: row.id, p_title: ch.title, p_due: null, p_minutes: ch.minutes ?? null });
        if (r.body?.ok) bump(c, "chore:assigned"); else refuse(c, `${m.role} chore ${ch.key} (zad_family_chore_assign)`, why(r));
      }
    }
    if (m.allowanceFromAdmin) {
      if (Number(row.balance ?? 0) >= m.allowanceFromAdmin) bump(c, "allowance:already");
      else {
        const r = await rpc(admin, "zad_send_allowance", { p_member: row.id, p_amount: m.allowanceFromAdmin });
        if (r.body?.ok) bump(c, "allowance:sent"); else refuse(c, `${m.role} allowance (zad_send_allowance)`, why(r));
      }
    }
  }

  // conflict probe (sa): ask the brain's booking guard about the same-time clash
  if (c === "sa") {
    const probe = adminM.appts?.[1];
    if (probe) {
      const r = await call("/functions/v1/zad-brain", {
        method: "POST", token: admin.token,
        body: JSON.stringify({ action: "booking_check", title: probe.title, kind: probe.kind, starts_at: nextWeekday(probe.weekday, probe.hhmm, f.tz), recurrence: "once", for_person: probe.forPerson }),
      });
      const lines = (r.body?.conflicts ?? []).map((x: any) => x.say);
      console.log(`  booking_check on the 2nd same-time appointment -> http ${r.status}, ${lines.length} conflict line(s)`);
      bump(c, lines.length ? "conflict:detected_by_guard" : "conflict:NOT_detected_by_guard");
      if (!lines.length) refuse(c, "conflict check (zad-brain booking_check)", `no conflict reported (http ${r.status}); the door itself accepted both rows`);
    }
  }

  // verify as admin
  const tz = f.tz;
  const bs = await rpc(admin, "zad_budget_state", { p_user: admin.id, p_tz: tz });
  const ms = await select(admin, "family_members", `family_id=eq.${familyId}&select=id`);
  const b = bs.body ?? {};
  console.log(`  verify ${c}: family ${familyId!.slice(0, 8)} members=${(ms.body ?? []).length} budget_state http ${bs.status}: ` +
    JSON.stringify(Object.fromEntries(Object.entries(Array.isArray(b) ? b[0] ?? {} : b).filter(([, v]) => typeof v === "number" || typeof v === "string").slice(0, 8))));
  console.log(`  users: ` + [...users.entries()].map(([r, u]) => `${r}=${u.id.slice(0, 8)}`).join(" "));
}

// ---- main ----
const chosen = ALL ? FAMILIES : FAMILIES.filter((f) => f.code === only);
if (!chosen.length) { console.error("usage: --family <code> | --all [--dry-run]; codes: " + FAMILIES.map((f) => f.code).join(",")); Deno.exit(2); }
if (DRY) { chosen.forEach(plan); console.log("\n(dry run: nothing written)"); Deno.exit(0); }
if (!ANON) { console.error("SUPABASE_ANON_KEY is required"); Deno.exit(2); }
const st = loadState();
for (const f of chosen) { console.log(`\n== seeding ${f.code}`); await seedFamily(st, f); }
console.log("\n=== SUMMARY: counts ===");
for (const [fam, c] of Object.entries(counts)) console.log(fam, JSON.stringify(c));
console.log(`\n=== REFUSALS (${refusals.length}) ===`);
for (const r of refusals) console.log(`[${r.family}] ${r.step}: ${r.reason}`);
