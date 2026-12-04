// P3.6: أداة قياس Precision/Recall لكاشف المواعيد الثابتة على بيانات حقيقية (صافية، من غير شبكة).
// المرجع (ground truth) = الالتزامات/الاشتراكات اللي المستخدم أكّدها فعلاً (قبل الكاشف أو من غيره)، والكاشف بيتشغّل بـknown=[]
// على معاملات نفس المستخدم. اللي الكاشف طلّعه ومالوش التزام مطابق = «غير مؤكد» (مش بالضرورة غلط، محتاج مراجعة المالك).
import { detectRecurringBills, normMerchant, type BankTxn } from "./recurringBills.ts";

export interface MeasureUser {
  txns: readonly BankTxn[];
  /** عناوين الالتزامات والاشتراكات المؤكدة النشطة. */
  confirmed: readonly string[];
}

export interface MeasureResult {
  users: number;
  candidates: number;
  matched: number; // مرشحات طابقت التزام مؤكد
  unconfirmed: number; // مرشحات من غير التزام مطابق: لازم مراجعة بشرية
  truth: number; // التزامات مؤكدة ليها ≥ minOcc معاملات بنفس الاسم (قابلة للكشف أصلاً)
  found: number; // من دول الكاشف لقاها
  precision: number | null; // matched ÷ candidates (حد أدنى: غير المؤكد ممكن يكون صح)
  recall: number | null; // found ÷ truth
}

const hit = (a: string, b: string) => a.length > 0 && b.length > 0 && (a.includes(b) || b.includes(a));

export function measureRecurringBills(users: readonly MeasureUser[], now: Date, minOcc = 3): MeasureResult {
  let candidates = 0, matched = 0, truth = 0, found = 0;
  for (const u of users) {
    const conf = u.confirmed.map(normMerchant).filter((k) => k.length > 0);
    const cands = detectRecurringBills(u.txns, [], now).map((c) => normMerchant(c.merchant));
    candidates += cands.length;
    matched += cands.filter((c) => conf.some((k) => hit(c, k))).length;
    const days = new Map<string, Set<string>>();
    for (const x of u.txns) {
      if (x.txn_kind && x.txn_kind !== "expense") continue;
      const key = normMerchant(x.merchant_name ?? x.title ?? "");
      if (key.length < 2) continue;
      const set = days.get(key) ?? new Set<string>();
      set.add(x.created_at.slice(0, 10));
      days.set(key, set);
    }
    for (const k of conf) {
      const n = Math.max(0, ...[...days].filter(([m]) => hit(m, k)).map(([, d]) => d.size));
      if (n < minOcc) continue;
      truth++;
      if (cands.some((c) => hit(c, k))) found++;
    }
  }
  return {
    users: users.length, candidates, matched, unconfirmed: candidates - matched, truth, found,
    precision: candidates ? matched / candidates : null,
    recall: truth ? found / truth : null,
  };
}
