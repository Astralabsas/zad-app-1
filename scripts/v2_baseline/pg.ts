// Postgres محلي مؤقت بساعة مزيفة (libfaketime) عشان now() في دوال SQL الحقيقية تمشي مع أيام المحاكاة.
// سلاسل السقالة + المايجريشنز بتتقرا من .github/workflows/edge-functions.yml (نفس اللي الـCI بيشغّله في sql-tests).

export const ROOT = new URL("../../", import.meta.url).pathname;
const BIN = Deno.env.get("PG_BIN") ?? "/usr/lib/postgresql/16/bin";
const FAKETIME_LIB = Deno.env.get("FAKETIME_LIB") ?? "/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1";
const PORT = "54617";

let dir = "";
let clockFile = "";

async function run(cmd: string, args: string[], opts: { env?: Record<string, string>; stdin?: string } = {}): Promise<string> {
  const child = new Deno.Command(cmd, {
    args,
    env: opts.env,
    cwd: ROOT,
    stdin: opts.stdin === undefined ? "null" : "piped",
    stdout: "piped",
    stderr: "piped",
  }).spawn();
  if (opts.stdin !== undefined) {
    const w = child.stdin.getWriter();
    await w.write(new TextEncoder().encode(opts.stdin));
    await w.close();
  }
  const out = await child.output();
  const err = new TextDecoder().decode(out.stderr);
  if (!out.success) throw new Error(`${cmd} ${args.join(" ")}\n${err}`);
  // دالة التنبؤ بالنقص بتبلع أخطاءها وبتطلعها warning: لازم توقف القياس.
  const warn = err.split("\n").find((l) => l.includes("WARNING:"));
  if (warn) throw new Error(`SQL warning: ${warn}`);
  return new TextDecoder().decode(out.stdout);
}

/** [iso] = "YYYY-MM-DDTHH:MM:00Z". */
export const clockLine = (iso: string) => `${iso.slice(0, 10)} ${iso.slice(11, 19)}`;
/** سطر psql بيغيّر ساعة السيرفر في نص السكريبت. */
export const tick = (iso: string) => `\\! echo '${clockLine(iso)}' > ${clockFile}\n`;
export const setClock = (iso: string) => Deno.writeTextFileSync(clockFile, clockLine(iso) + "\n");

export async function start(): Promise<void> {
  dir = await Deno.makeTempDir({ prefix: "zadv2pg" });
  clockFile = `${dir}/clock`;
  setClock("2026-09-01T00:00:00Z");
  await run(`${BIN}/initdb`, ["-D", `${dir}/data`, "-U", "postgres", "-A", "trust", "-E", "UTF8", "--locale=C.UTF-8"]);
  const status = await new Deno.Command(`${BIN}/pg_ctl`, {
    args: ["-D", `${dir}/data`, "-w", "-l", `${dir}/log`, "start", "-o",
      `-k ${dir} -p ${PORT} -c listen_addresses='' -c fsync=off -c autovacuum=off -c timezone=UTC`],
    env: {
      LD_PRELOAD: FAKETIME_LIB, FAKETIME_TIMESTAMP_FILE: clockFile, FAKETIME_NO_CACHE: "1",
      DONT_FAKE_MONOTONIC: "1", TZ: "UTC",
    },
    stdout: "null",
    stderr: "null",
  }).output();
  if (!status.success) throw new Error(`pg_ctl start failed:\n${await Deno.readTextFile(`${dir}/log`)}`);
}

export async function stop(): Promise<void> {
  if (!dir) return;
  await run(`${BIN}/pg_ctl`, ["-D", `${dir}/data`, "-m", "immediate", "stop"]).catch((e) => console.error(String(e)));
  await Deno.remove(dir, { recursive: true });
  dir = "";
}

const conn = (db: string) => ["-h", dir, "-p", PORT, "-U", "postgres", "-d", db, "-X", "-q", "-A", "-t", "-v", "ON_ERROR_STOP=1"];

export const sql = (db: string, script: string) => run(`${BIN}/psql`, [...conn(db), "-f", "-"], { stdin: script });

/** صفوف استعلام كـJSON. */
export async function rows<T = Record<string, unknown>>(db: string, query: string, prelude = ""): Promise<T[]> {
  const out = await sql(db, `${prelude}\nselect '@@' || coalesce(json_agg(q), '[]')::text from (${query}) q;\n`);
  return JSON.parse(out.slice(out.lastIndexOf("@@") + 2));
}

export async function createDb(db: string): Promise<void> {
  await run(`${BIN}/createdb`, ["-h", dir, "-p", PORT, "-U", "postgres", db]);
}

export const file = (db: string, path: string) => run(`${BIN}/psql`, [...conn(db), "-f", path]);

/** ملفات سلسلة التست [test] في الـCI، من غير ملف التست نفسه. */
export function chain(test: string): string[] {
  const yml = Deno.readTextFileSync(`${ROOT}.github/workflows/edge-functions.yml`);
  const line = yml.split("\n").filter((l) => l.trim().endsWith(`supabase/sql/tests/${test}.sql`)).at(-1);
  if (!line) throw new Error(`no CI chain for ${test}`);
  return line.trim().split(/\s+/).slice(0, -1);
}

export async function loadChain(db: string, test: string): Promise<void> {
  await createDb(db);
  for (const f of chain(test)) await file(db, f);
}

/** جملة واحدة من مايجريشن حقيقية (من [start] لحد أول [end])، من غير ما نعيد كتابتها. */
export function statement(migration: string, start: string, end: string): string {
  const text = Deno.readTextFileSync(`${ROOT}supabase/migrations/${migration}`);
  const a = text.indexOf(start);
  const b = text.indexOf(end, a);
  if (a < 0 || b < 0) throw new Error(`statement not found in ${migration}: ${start}`);
  return text.slice(a, b + end.length) + "\n";
}

export const q = (v: unknown): string =>
  v === null || v === undefined ? "null" : typeof v === "number" || typeof v === "boolean" ? String(v) : `'${String(v).replaceAll("'", "''")}'`;
