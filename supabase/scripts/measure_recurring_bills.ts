// P3.6: قياس Precision/Recall لكاشف المواعيد الثابتة على الحي. قراية بس (GET على PostgREST بمفتاح service)، مابيكتبش حاجة.
//   MEASURE_SUPABASE_URL=https://<ref>.supabase.co MEASURE_SERVICE_KEY=... \
//   deno run --allow-net --allow-env supabase/scripts/measure_recurring_bills.ts
// الناتج أرقام مجمّعة بس (من غير أسماء ولا مبالغ). معيار فتح ZAD_RECURRING_BILLS: يحدده المالك بعد ما يشوف الأرقام.
import { measureRecurringBills, type MeasureUser } from "../functions/_shared/or/recurringBillsMeasure.ts";

const url = (Deno.env.get("MEASURE_SUPABASE_URL") ?? "").replace(/\/+$/, "");
const key = Deno.env.get("MEASURE_SERVICE_KEY") ?? "";
if (!url || !key) {
  console.error("needs MEASURE_SUPABASE_URL and MEASURE_SERVICE_KEY (read-only use)");
  Deno.exit(2);
}
// deno-lint-ignore no-explicit-any
async function get(path: string): Promise<any[]> {
  // deno-lint-ignore no-explicit-any
  const out: any[] = [];
  for (let from = 0;; from += 1000) {
    const r = await fetch(`${url}/rest/v1/${path}`, {
      method: "GET",
      headers: { apikey: key, Authorization: `Bearer ${key}`, Range: `${from}-${from + 999}` },
    });
    if (!r.ok) throw new Error(`${path}: ${r.status}`);
    const rows = await r.json();
    out.push(...rows);
    if (rows.length < 1000) return out;
  }
}
const since = new Date(Date.now() - 200 * 86_400_000).toISOString();
const [tx, obs, subs] = await Promise.all([
  get(`zad_transactions?select=user_id,id,title,merchant_name,amount,created_at,txn_kind&txn_kind=eq.expense&created_at=gte.${since}&order=id`),
  get("zad_obligations?select=user_id,title&active=eq.true&confirmed=eq.true&order=id"),
  get("zad_subscriptions?select=user_id,title&is_active=eq.true&order=id"),
]);
const by = new Map<string, { txns: MeasureUser["txns"][number][]; confirmed: string[] }>();
const u = (id: string) => by.get(id) ?? by.set(id, { txns: [], confirmed: [] }).get(id)!;
for (const t of tx) u(t.user_id).txns.push(t);
for (const o of [...obs, ...subs]) u(o.user_id).confirmed.push(o.title);
console.log(JSON.stringify(measureRecurringBills([...by.values()], new Date()), null, 2));
