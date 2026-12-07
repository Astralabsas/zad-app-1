// بديل صغير لـSupabaseClient فوق صفوف في الذاكرة، عشان نشغّل مسار الكود الحقيقي من غير PostgREST.
// نقل داتا بس: مفيش منطق منتج. جدول أو عامل مش معروف بيتسجل في [unsupported] والقياس بيقع.
// كل بيت لوحده، فمفيش صفوف بيت تاني تتفلتر بالغلط.
// deno-lint-ignore-file no-explicit-any

export type Row = Record<string, any>;
export const unsupported = new Set<string>();

const like = (v: unknown, pat: string) =>
  new RegExp(`^${pat.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/[%*]/g, ".*")}$`, "i").test(String(v ?? ""));

function test(row: Row, col: string, op: string, val: any): boolean {
  const v = row[col] ?? null;
  switch (op) {
    case "eq": return String(v) === String(val);
    case "neq": return String(v) !== String(val);
    case "is": return val === null || val === "null" ? v === null : String(v) === String(val);
    case "in": return (val as unknown[]).map(String).includes(String(v));
    case "gt": return v !== null && String(v) > String(val);
    case "gte": return v !== null && String(v) >= String(val);
    case "lt": return v !== null && String(v) < String(val);
    case "lte": return v !== null && String(v) <= String(val);
    case "like":
    case "ilike": return like(v, String(val));
    default:
      unsupported.add(`operator ${op}`);
      return false;
  }
}

class Query implements PromiseLike<{ data: any; error: null; count: number }> {
  #rows: Row[];
  #single = false;
  constructor(rows: Row[]) {
    this.#rows = [...rows];
  }
  #where(col: string, op: string, val: any) {
    this.#rows = this.#rows.filter((r) => test(r, col, op, val));
    return this;
  }
  select() { return this; }
  eq(c: string, v: any) { return this.#where(c, "eq", v); }
  neq(c: string, v: any) { return this.#where(c, "neq", v); }
  is(c: string, v: any) { return this.#where(c, "is", v); }
  in(c: string, v: any[]) { return this.#where(c, "in", v); }
  gt(c: string, v: any) { return this.#where(c, "gt", v); }
  gte(c: string, v: any) { return this.#where(c, "gte", v); }
  lt(c: string, v: any) { return this.#where(c, "lt", v); }
  lte(c: string, v: any) { return this.#where(c, "lte", v); }
  like(c: string, v: string) { return this.#where(c, "like", v); }
  or(expr: string) {
    const terms = expr.split(",").map((t) => {
      const [col, op, ...rest] = t.split(".");
      return { col, op, val: rest.join(".") };
    });
    this.#rows = this.#rows.filter((r) => terms.some((t) => test(r, t.col, t.op, t.val)));
    return this;
  }
  order(col: string, o: { ascending?: boolean } = {}) {
    const dir = o.ascending === false ? -1 : 1;
    this.#rows.sort((a, b) => String(a[col] ?? "").localeCompare(String(b[col] ?? "")) * dir);
    return this;
  }
  limit(n: number) {
    this.#rows = this.#rows.slice(0, n);
    return this;
  }
  maybeSingle() {
    this.#single = true;
    return this;
  }
  then<A = { data: any; error: null; count: number }, B = never>(
    ok?: ((v: { data: any; error: null; count: number }) => A | PromiseLike<A>) | null,
    bad?: ((e: unknown) => B | PromiseLike<B>) | null,
  ): PromiseLike<A | B> {
    const data = this.#single ? this.#rows[0] ?? null : this.#rows;
    return Promise.resolve({ data, error: null, count: this.#rows.length }).then(ok, bad);
  }
}

export function fakeSb(tables: Record<string, Row[]>, rpcs: Record<string, (args: any) => unknown> = {}): any {
  return {
    from(name: string) {
      if (!(name in tables)) unsupported.add(`table ${name}`);
      return new Query(tables[name] ?? []);
    },
    async rpc(name: string, args: any) {
      if (!(name in rpcs)) {
        unsupported.add(`rpc ${name}`);
        return { data: null, error: { message: `rpc ${name} not provided` } };
      }
      return { data: await rpcs[name](args), error: null };
    },
  };
}
