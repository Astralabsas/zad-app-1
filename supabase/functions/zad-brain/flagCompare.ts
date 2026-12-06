// قياس ZAD_LAYERED_SOLVE وZAD_HYBRID_MEMORY على داتا حقيقية، قراية بس، من غير ما يفتح أي فلاج (قرار المالك
// ٢٠٢٦-١٢-٠٣). بيشغّل القديم والجديد على نفس المدخلات ويطلّع أرقام مجمّعة. أي طلب غير GET/HEAD بيترفض هنا، وPostgREST
// بيشغّل GET على RPC جوه ترانزاكشن read only.
//
//   cd supabase/functions
//   SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... deno run -A zad-brain/flagCompare.ts [--users 50] [--queries 5]
//       [--user <uuid>] [--show]   (--show بيطبع نص الملاحظات: لحسابك إنت بس، ولازم --user)
//       [--embed]                  (بيبعت نص رسايل العملا لموديل الـembedding: مفتاح مدفوع بس)

import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import type { SolveFn } from "../_shared/or/layeredSolve.ts";
import { hybridRank } from "./hybridMemoryWiring.ts";
import { inventoryOwnerFilter } from "./inventoryRow.ts";
import { layeredPlan } from "./layeredWiring.ts";
import { rankMemoryForMessage } from "./memoryRank.ts";
import { type BudgetListRow, type BudgetPlan, budgetCandidates, type Candidate, latestPaid, planOnBudget, type PricePaid } from "./restockBudget.ts";
import { householdUserIds, loadRestockVerdicts } from "./restockJudge.ts";

export function readOnlyFetch(base: typeof fetch = fetch): typeof fetch {
  return (input, init) => {
    const method = (init?.method ?? (input instanceof Request ? input.method : "GET")).toUpperCase();
    if (method !== "GET" && method !== "HEAD") return Promise.reject(new Error(`read-only: ${method} refused`));
    return base(input, init);
  };
}

// ── الميزانية ────────────────────────────────────────────────────────────────

export interface PlanCompare {
  /** الطبقات رمت: الإنتاج كان هيرجع للقديم. */
  fellBack: boolean;
  differs: boolean;
  essentials: [number, number];
  items: [number, number];
  spent: [number, number];
  ms: [number, number];
}

const essentials = (p: BudgetPlan) => p.buy.filter((b) => b.tier === "essential").length;
const bought = (p: BudgetPlan) => p.buy.map((b) => b.name).sort().join("|");

export async function comparePlans(candidates: ReadonlyArray<Candidate>, budget: number, solve?: SolveFn): Promise<PlanCompare> {
  const t0 = performance.now();
  const old = planOnBudget(candidates, budget);
  const t1 = performance.now();
  let next = old;
  let fellBack = false;
  try {
    next = await layeredPlan(candidates, budget, solve);
  } catch {
    fellBack = true;
  }
  const t2 = performance.now();
  return {
    fellBack,
    differs: bought(old) !== bought(next),
    essentials: [essentials(old), essentials(next)],
    items: [old.buy.length, next.buy.length],
    spent: [old.spent, next.spent],
    ms: [t1 - t0, t2 - t1],
  };
}

const avg = (xs: number[]) => xs.length ? Math.round(xs.reduce((s, x) => s + x, 0) / xs.length * 100) / 100 : 0;

export function summarizePlans(rows: ReadonlyArray<PlanCompare>) {
  const side = (i: 0 | 1) => ({
    avgEssentials: avg(rows.map((r) => r.essentials[i])),
    avgItems: avg(rows.map((r) => r.items[i])),
    avgSpent: avg(rows.map((r) => r.spent[i])),
    avgMs: avg(rows.map((r) => r.ms[i])),
  });
  return {
    cases: rows.length,
    differs: rows.filter((r) => r.differs).length,
    layeredFellBack: rows.filter((r) => r.fellBack).length,
    moreEssentials: rows.filter((r) => r.essentials[1] > r.essentials[0]).length,
    fewerEssentials: rows.filter((r) => r.essentials[1] < r.essentials[0]).length,
    current: side(0),
    layered: side(1),
  };
}

// ── الذاكرة ──────────────────────────────────────────────────────────────────

export type Note = { id: string; scope: string; note: string; confidence: number; evidence_count?: number; last_seen?: string | null };

/** ترتيب الإنتاج الحالي: المتشابه دلالياً الأول وبعده ترتيب الكلمات (index.ts، من غير ترقية الروابط بعده). */
export function currentOrder<T extends { id: string }>(keyword: T[], semanticIds: string[]): T[] {
  const at = new Map(semanticIds.map((id, i) => [id, i]));
  const first = keyword.filter((m) => at.has(m.id)).sort((a, b) => at.get(a.id)! - at.get(b.id)!);
  return [...first, ...keyword.filter((m) => !at.has(m.id))].slice(0, 12);
}

export interface RankCompare {
  /** الهجين رجّع null: الإنتاج كان هيكمّل بالقديم. */
  fellBack: boolean;
  orderDiffers: boolean;
  /** من أول ٣ في القديم، كام فضلوا في أول ٣ في الجديد. */
  top3Same: number;
  /** نتايج الهجين اللي مش في الـ١٢ المرشحين فبتترمي. */
  hitsDropped: number;
}

export function compareRankings(old: string[], hybrid: string[] | null, hits: string[]): RankCompare {
  const next = hybrid ?? old;
  const top = new Set(next.slice(0, 3));
  return {
    fellBack: hybrid === null,
    orderDiffers: old.join("|") !== next.join("|"),
    top3Same: old.slice(0, 3).filter((id) => top.has(id)).length,
    hitsDropped: hits.filter((id) => !old.includes(id)).length,
  };
}

export function summarizeRankings(rows: ReadonlyArray<RankCompare>) {
  return {
    cases: rows.length,
    hybridFellBack: rows.filter((r) => r.fellBack).length,
    orderDiffers: rows.filter((r) => r.orderDiffers).length,
    top3Differs: rows.filter((r) => r.top3Same < 3 && !r.fellBack).length,
    avgHitsDropped: avg(rows.map((r) => r.hitsDropped)),
  };
}

/** RPC بـGET: القيم الفاضية تتشال (كانت هتتبعت كنص "null")، والمتجه نص. */
export function getArgs(args: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(
    Object.entries(args).filter(([, v]) => v !== null && v !== undefined)
      .map(([k, v]) => [k, Array.isArray(v) ? `[${v.map((n) => Number(n).toFixed(5)).join(",")}]` : v]),
  );
}

export async function compareMemory(
  // deno-lint-ignore no-explicit-any
  sb: any,
  userId: string,
  message: string,
  vec: number[] | null,
  notes: Note[],
  errors: string[] = [],
): Promise<{ result: RankCompare; current: Note[]; hybrid: Note[] | null }> {
  let hits: string[] = [];
  const getOnly = {
    rpc: async (fn: string, args: Record<string, unknown>) => {
      const res = await sb.rpc(fn, getArgs(args), { get: true });
      if (res.error) errors.push(`${fn}: ${res.error.message}`);
      else if (fn === "zad_memory_hybrid_search") hits = ((res.data ?? []) as Array<{ id: string }>).map((r) => r.id);
      return res;
    },
  };
  const keyword = rankMemoryForMessage(notes, message) as Note[];
  let semantic: string[] = [];
  if (vec) {
    const { data } = await getOnly.rpc("zad_memory_semantic_search", { p_user: userId, p_query_embedding: vec, p_limit: 8 });
    semantic = ((data ?? []) as Array<{ id: string }>).map((r) => r.id);
  }
  const current = currentOrder(keyword, semantic);
  const hybrid = await hybridRank(getOnly, userId, message, vec, keyword);
  return { result: compareRankings(current.map((m) => m.id), hybrid?.map((m) => m.id) ?? null, hits), current, hybrid };
}

// ── التشغيل ──────────────────────────────────────────────────────────────────

async function budgetCases(sb: SupabaseClient, userId: string, errors: string[]): Promise<PlanCompare[]> {
  const familyId = await householdFamilyId(sb, userId);
  const users = await householdUserIds(sb, userId, familyId);
  const { data: me } = await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
  const [verdictOf, inv, list, paid] = await Promise.all([
    loadRestockVerdicts(sb, userId, familyId),
    sb.from("zad_inventory").select("item_name,category,quantity,low_stock_threshold,restock_mode,restock_cycle_days,created_at")
      .or(inventoryOwnerFilter(userId, familyId)).limit(300),
    sb.from("zad_shopping_list").select("item_name,estimated_price").or(householdFilter(userId, familyId)).eq("is_purchased", false).limit(100),
    sb.from("price_index").select("item_name,price,timestamp").in("user_id", users).eq("currency", me?.currency ?? "")
      .order("timestamp", { ascending: false }).limit(500),
  ]);
  if (inv.error || list.error) {
    errors.push(`budget read: ${(inv.error ?? list.error)!.message}`);
    return [];
  }
  const inventory = ((inv.data ?? []) as Array<Parameters<typeof verdictOf>[0]>).map((row) => ({ item_name: row.item_name, verdict: verdictOf(row) }));
  const candidates = budgetCandidates(inventory, (list.data ?? []) as BudgetListRow[], latestPaid((paid.data ?? []) as PricePaid[]));
  const total = candidates.reduce((s, c) => s + (c.price ?? 0), 0);
  if (total <= 0) return [];
  // مفيش سجل للميزانيات اللي اتطلبت: ربع ونص وتلات أرباع تمن الناقص.
  const out: PlanCompare[] = [];
  for (const share of [0.25, 0.5, 0.75]) out.push(await comparePlans(candidates, Math.round(total * share * 100) / 100));
  return out;
}

export interface CollectOptions {
  maxUsers: number;
  perUser: number;
  only?: string;
  show?: boolean;
  embed?: ((text: string) => Promise<number[] | null>) | null;
}

/** يجمع الحالات القديمة/الجديدة من الداتا الحقيقية (قراية بس: الـclient لازم يكون بـreadOnlyFetch أو المنادي مابيكتبش بيه). */
export async function collectComparisons(sb: SupabaseClient, o: CollectOptions, errors: string[]) {
  const { maxUsers, perUser, only, show = false, embed = null } = o;
  type Row = { user_id: string; text?: string };
  const rows = (table: string, res: { data: unknown; error: { message: string } | null }): Row[] => {
    if (res.error) throw new Error(`${table}: ${res.error.message}`);
    return (res.data ?? []) as Row[];
  };
  let inventoryRead = sb.from("zad_inventory").select("user_id");
  if (only) inventoryRead = inventoryRead.eq("user_id", only);
  const owners = rows("zad_inventory", await inventoryRead.limit(5000));
  let turnRead = sb.from("zad_chat_turns").select("user_id,text").eq("role", "user");
  if (only) turnRead = turnRead.eq("user_id", only);
  const turns = rows("zad_chat_turns", await turnRead.order("created_at", { ascending: false }).limit(5000));

  const plans: PlanCompare[] = [];
  const planUsers = new Set<string>();
  for (const userId of [...new Set(owners.map((r) => r.user_id))].slice(0, maxUsers)) {
    const got = await budgetCases(sb, userId, errors);
    if (got.length) planUsers.add(userId);
    plans.push(...got);
  }

  const messages = new Map<string, string[]>();
  for (const r of turns) {
    const kept = messages.get(r.user_id) ?? [];
    if (r.text?.trim() && kept.length < perUser) messages.set(r.user_id, [...kept, r.text]);
  }
  const ranks: RankCompare[] = [];
  const rankUsers = new Set<string>();
  let embedded = 0;
  for (const [userId, texts] of [...messages].slice(0, maxUsers)) {
    const { data, error } = await sb.rpc("zad_memory_live_notes", { p_user: userId, p_limit: 20 }, { get: true });
    if (error) errors.push(`zad_memory_live_notes: ${error.message}`);
    const notes = (data ?? []) as Note[];
    if (!notes.length) continue;
    for (const text of texts) {
      const vec = embed ? await embed(text) : null;
      if (vec) embedded++;
      const r = await compareMemory(sb, userId, text, vec, notes, errors);
      ranks.push(r.result);
      rankUsers.add(userId);
      if (show) {
        console.log(`\n> ${text}\n  current: ${r.current.slice(0, 3).map((m) => m.note).join(" | ")}`);
        console.log(`  hybrid:  ${(r.hybrid ?? r.current).slice(0, 3).map((m) => m.note).join(" | ")}`);
      }
    }
  }
  return { plans, ranks, embedded, planHouseholds: planUsers.size, rankHouseholds: rankUsers.size };
}

async function main(args: string[]): Promise<void> {
  const value = (name: string) => args.includes(name) ? args[args.indexOf(name) + 1] : undefined;
  const only = value("--user");
  const show = args.includes("--show");
  if (show && !only) throw new Error("--show prints note text: use it with --user <your own id>");
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) throw new Error("set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY");
  const sb = createClient(url, key, { auth: { persistSession: false }, global: { fetch: readOnlyFetch() } });
  const embed = args.includes("--embed") ? (await import("./callModel.ts")).embedText : null;
  const errors: string[] = [];
  const { plans, ranks, embedded } = await collectComparisons(sb, {
    maxUsers: Number(value("--users") ?? 50),
    perUser: Number(value("--queries") ?? 5),
    only,
    show,
    embed,
  }, errors);

  console.log(JSON.stringify({
    layeredSolve: summarizePlans(plans),
    hybridMemory: { ...summarizeRankings(ranks), queriesWithEmbedding: embedded },
    readErrors: errors.length,
    firstErrors: [...new Set(errors)].slice(0, 5),
  }, null, 2));
}

if (import.meta.main) await main(Deno.args);
