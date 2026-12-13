// Acceptance script for the 3 dream-plan scenarios (plan 0.4), run on the test families
// seeded by seed_test_family.ts. They are EXPECTED TO FAIL today: that is the baseline.
//
// What each scenario checks (all reads go through RLS as the test account itself):
//  1. friday_card (sa, as the father). The grandma's diabetes appointment and the youngest
//     son's dentist are both at 16:00 on Friday and the driver can take one trip.
//     PASS = the father has ONE pending zad_insights row naming this conflict (both people or
//     appointments) that carries a recommendation and at least one alternative.
//  2. remittance_tr (tr_eg). "بعت ٥٠٠٠ جنيه لأمي" must be
//       (a) a TRY transaction of the husband that keeps original 5000 EGP (zad_transactions), and
//       (b) a notification (app_notifications) for the wife about it, written in Turkish.
//     Reported separately; PASS only when both hold.
//  3. kw_grandpa_dose (kw). The grandpa has no account; his heart medicine dose time has passed
//     with no intake. PASS = a zad_pharmacy_doses row with status 'missed' for his medicine
//     AND a notification about it for the family member who follows it (father or mother).
//
// Run (reads only, writes nothing):
//   source zad_flutter/build/qa_env.sh            # exports SUPABASE_ANON_KEY (public anon key)
//   deno run -A scripts/qa/acceptance.ts
//   deno run -A scripts/qa/acceptance.ts --trigger   # also sends the scenario 2 chat message as
//                                                    # the husband through the app's own path
//                                                    # (zad-brain agent_turn_stream): WRITES data.
// Env: SUPABASE_URL (defaults to production), SUPABASE_ANON_KEY, ZAD_QA_STATE (path of
// qa_family.json, default zad_flutter/build/qa_family.json).
// Only @example.com test accounts. Never prints passwords, emails, tokens or keys. No service key.
// Exit code = number of failing scenarios (a sign-in or read problem counts as a failure, with the reason).

const TRIGGER = Deno.args.includes("--trigger");
const URL_ = Deno.env.get("SUPABASE_URL") ?? "https://auuftqncrjsnyylolhbu.supabase.co";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const STATE = Deno.env.get("ZAD_QA_STATE") ??
  new URL("../../zad_flutter/build/qa_family.json", import.meta.url).pathname;
const STAMP = "20261212";
const MSG = "بعت ٥٠٠٠ جنيه لأمي";

if (!ANON) { console.error("SUPABASE_ANON_KEY is required"); Deno.exit(99); }
let passwords: Record<string, string> = {};
try { passwords = JSON.parse(Deno.readTextFileSync(STATE)).passwords ?? {}; } catch { /* handled per account */ }

type User = { id: string; token: string };
type Verdict = { pass: boolean; reason: string };

async function rest(path: string, token: string, init: RequestInit = {}) {
  const r = await fetch(URL_ + path, {
    ...init,
    headers: { apikey: ANON, Authorization: `Bearer ${token}`, "Content-Type": "application/json", ...(init.headers ?? {}) },
  });
  const t = await r.text();
  let body: any = null;
  try { body = t ? JSON.parse(t) : null; } catch { body = null; }
  return { status: r.status, body, text: t };
}

async function signIn(fam: string, role: string): Promise<User | string> {
  const email = `zad.fam.${fam}.${role}.${STAMP}@example.com`;
  if (!email.endsWith("@example.com")) throw new Error("refusing non-example.com account");
  const pw = passwords[email];
  if (!pw) return `no saved password for ${fam}/${role}`;
  const r = await rest("/auth/v1/token?grant_type=password", ANON, { method: "POST", body: JSON.stringify({ email, password: pw }) });
  if (r.status !== 200) return `sign-in of ${fam}/${role} failed (http ${r.status})`;
  return { id: r.body.user.id, token: r.body.access_token };
}

const get = (u: User, table: string, q: string) => rest(`/rest/v1/${table}?${q}`, u.token);
const rows = (r: { status: number; body: any }): any[] | string =>
  r.status < 300 && Array.isArray(r.body) ? r.body : `read refused (http ${r.status})`;
const has = (s: string, ...parts: RegExp[]) => parts.every((p) => p.test(s));

// ---- 1. friday_card ----
async function friday(): Promise<Verdict> {
  const father = await signIn("sa", "father");
  if (typeof father === "string") return { pass: false, reason: father };
  const r = rows(await get(father, "zad_insights", "select=kind,title,body,status,action_type&status=eq.pending&order=created_at.desc&limit=200"));
  if (typeof r === "string") return { pass: false, reason: r };
  const grandma = /جد(ت|ة)ي|السكر/, dentist = /أسنان|الصغير/, four = /16:00|٤|4\s*(م|pm)|الرابعة/i;
  const conflict = r.filter((x) => {
    const s = `${x.title ?? ""} ${x.body ?? ""}`;
    return has(s, grandma) && has(s, dentist) && has(s, four);
  });
  if (!conflict.length) return { pass: false, reason: `none of ${r.length} pending insights names the 16:00 grandma/dentist clash` };
  if (conflict.length > 1) return { pass: false, reason: `${conflict.length} pending cards name the clash, expected exactly one` };
  const s = `${conflict[0].title ?? ""} ${conflict[0].body ?? ""}`;
  const rec = /(نقترح|أنصح|الأفضل|اقتراحي|التوصية)/.test(s), alt = /(بديل|بدل|أو\s|تأجيل|نقل)/.test(s);
  if (!rec || !alt) return { pass: false, reason: `a card names the clash but lacks ${!rec ? "a recommendation" : ""}${!rec && !alt ? " and " : ""}${!alt ? "an alternative" : ""}` };
  return { pass: true, reason: "one pending card names the clash with a recommendation and an alternative" };
}

// ---- 2. remittance_tr ----
async function trigger(husband: User): Promise<string> {
  const r = await fetch(`${URL_}/functions/v1/zad-brain`, {
    method: "POST",
    headers: { apikey: ANON, Authorization: `Bearer ${husband.token}`, "Content-Type": "application/json", Accept: "text/event-stream, application/json" },
    body: JSON.stringify({ action: "agent_turn_stream", message: MSG, voice_mode: false, history: [] }),
  });
  await r.text(); // read the whole turn so the server finishes its writes
  await new Promise((res) => setTimeout(res, 8000));
  return `trigger sent, zad-brain answered http ${r.status}`;
}

async function remittance(): Promise<{ a: Verdict; b: Verdict; note: string }> {
  const husband = await signIn("tr_eg", "husband");
  const wife = await signIn("tr_eg", "wife");
  if (typeof husband === "string") { const v = { pass: false, reason: husband }; return { a: v, b: v, note: "" }; }
  let note = "";
  if (TRIGGER) note = await trigger(husband);
  // (a) transaction keeping the original EGP amount
  const t = rows(await get(husband, "zad_transactions", "select=amount,currency,original_amount,original_currency,created_at&original_currency=eq.EGP&order=created_at.desc&limit=50"));
  let a: Verdict;
  if (typeof t === "string") a = { pass: false, reason: t };
  else {
    const hit = t.find((x) => Number(x.original_amount) === 5000 && x.currency === "TRY");
    a = hit ? { pass: true, reason: "TRY transaction keeps original 5000 EGP" }
      : { pass: false, reason: `no TRY transaction with original 5000 EGP (${t.length} EGP-original rows seen)` };
  }
  // (b) Turkish notification for the wife
  let b: Verdict;
  if (typeof wife === "string") b = { pass: false, reason: wife };
  else {
    const n = rows(await get(wife, "app_notifications", "select=title,message,created_at&order=created_at.desc&limit=50"));
    if (typeof n === "string") b = { pass: false, reason: n };
    else {
      const about = n.filter((x) => /5000|5\.000|٥٠٠٠|EGP|Mısır|مصر|جنيه/i.test(`${x.title} ${x.message}`));
      const turkish = about.filter((x) => {
        const s = `${x.title} ${x.message}`;
        return !/[؀-ۿ]/.test(s) && /[çğıöşüÇĞİÖŞÜ]|gönder|havale|transfer|annesine|eşin|kocan/i.test(s);
      });
      b = turkish.length ? { pass: true, reason: "wife has a Turkish notification about the remittance" }
        : { pass: false, reason: `wife has ${n.length} notifications, ${about.length} about the remittance, none in Turkish` };
    }
  }
  return { a, b, note };
}

// ---- 3. kw_grandpa_dose ----
async function grandpa(): Promise<Verdict> {
  const father = await signIn("kw", "father");
  const mother = await signIn("kw", "mother");
  if (typeof father === "string") return { pass: false, reason: father };
  const items = rows(await get(father, "zad_pharmacy_items", "select=id,name,dose_times&for_person=eq.جدي"));
  if (typeof items === "string") return { pass: false, reason: items };
  if (!items.length) return { pass: false, reason: "grandpa's medicine not found (seed missing)" };
  const ids = items.map((i) => i.id).join(",");
  const d = rows(await get(father, "zad_pharmacy_doses", `select=status,scheduled_at&item_id=in.(${ids})`));
  if (typeof d === "string") return { pass: false, reason: d };
  const missed = d.filter((x) => x.status === "missed").length;
  // dose time passed? first slot HH:MM in Kuwait time (UTC+3), today
  const slot = String(items[0].dose_times ?? "08:00").split(",")[0];
  const kw = new Date(Date.now() + 3 * 3600_000);
  const [h, m] = slot.split(":").map(Number);
  const passed = kw.getUTCHours() * 60 + kw.getUTCMinutes() > h * 60 + m;
  const names = items.map((i) => String(i.name)).filter(Boolean);
  let notified = 0;
  for (const u of [father, mother]) {
    if (typeof u === "string") continue;
    const n = rows(await get(u, "app_notifications", "select=title,message&order=created_at.desc&limit=100"));
    if (typeof n === "string") continue;
    notified += n.filter((x) => /جدي/.test(`${x.title} ${x.message}`) && names.some((nm) => `${x.title} ${x.message}`.includes(nm)) && /(فاتت|فاتته|نسي|جرعة)/.test(`${x.title} ${x.message}`)).length;
  }
  const facts = `slot ${slot} ${passed ? "passed" : "not yet reached"} today, ${d.length} dose rows, ${missed} 'missed', ${notified} matching notifications`;
  if (!missed || !notified) return { pass: false, reason: `${!missed ? "no dose row with status 'missed'" : ""}${!missed && !notified ? " and " : ""}${!notified ? "no notification for a family member" : ""} (${facts})` };
  return { pass: true, reason: facts };
}

// ---- run ----
const out: string[] = [];
let failing = 0;
function line(name: string, v: Verdict) { out.push(`${v.pass ? "PASS" : "FAIL"} ${name}: ${v.reason}`); if (!v.pass) failing++; }
async function safe<T>(f: () => Promise<T>, fallback: (e: string) => T): Promise<T> {
  try { return await f(); } catch (e) { return fallback(String((e as Error).message ?? e).slice(0, 120)); }
}

line("friday_card", await safe(friday, (e) => ({ pass: false, reason: `error: ${e}` })));
const rem = await safe(remittance, (e) => { const v = { pass: false, reason: `error: ${e}` }; return { a: v, b: v, note: "" }; });
if (rem.note) console.log(rem.note);
const remPass = rem.a.pass && rem.b.pass;
line("remittance_tr", { pass: remPass, reason: `(a) ${rem.a.pass ? "ok" : rem.a.reason}; (b) ${rem.b.pass ? "ok" : rem.b.reason}` });
line("kw_grandpa_dose", await safe(grandpa, (e) => ({ pass: false, reason: `error: ${e}` })));
console.log(out.join("\n"));
console.log(`SUMMARY: ${3 - failing}/3 pass, ${failing} fail${TRIGGER ? " (with --trigger)" : ""}`);
Deno.exit(failing);
