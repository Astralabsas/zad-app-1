// Data for scripts/qa/seed_test_family.ts. One entry per test household.
// Emails: zad.fam.<code>.<role>.20261212@example.com. Only @example.com.

export type Obligation = {
  key: string; title: string; amount: number;
  kind: "rent" | "installment" | "debt" | "tuition" | "utility" | "other";
  due_day?: number; recurrence?: "monthly" | "quarterly" | "yearly" | "once";
  provider?: string; total_installments?: number;
};
export type Txn = {
  key: string; title: string; amount: number; category?: string;
  txn_kind?: "expense" | "income"; wallet?: "cash" | "card" | "bank";
  currency?: string; for_person?: string;
};
export type Pantry = { key: string; name: string; qty: number; unit?: string; category?: string };
export type Shop = { key: string; name: string; qty: number; price: number; priority?: "low" | "medium" | "high" };
export type Medicine = {
  key: string; name: string; dosage?: string; times: string; perDay: number;
  qty: number; unit?: string; forPerson?: string;
};
export type Appt = {
  key: string; title: string; kind: "medical" | "family" | "personal" | "work" | "errand";
  /** next occurrence of this weekday (0=Sun..6=Sat) at HH:MM, account-zone offset */
  weekday: number; hhmm: string; forPerson?: string; place?: string;
};
export type Person = { key: string; name: string; relation: string; age: number };
export type Chore = { key: string; title: string; minutes?: number };
export type Taste = { item: string; liked: boolean };

export type Member = {
  role: string;
  admin?: boolean;          // creates the family (exactly one per family)
  asChild?: boolean;        // father marks this member as child via traits RPC
  birthYear?: number;
  country: string; currency: string;
  monthlyBudget?: number;
  obligations?: Obligation[]; txns?: Txn[]; pantry?: Pantry[]; shopping?: Shop[];
  medicines?: Medicine[]; appts?: Appt[]; persons?: Person[]; cars?: string[];
  chores?: Chore[]; tastes?: Taste[];
  allowanceFromAdmin?: number; // admin sends this much via zad_send_allowance
};
export type Family = { code: string; name: string; tz: string; notes: string; members: Member[] };

const SA = { country: "SA", currency: "SAR" };
const AE = { country: "AE", currency: "AED" };
const KW = { country: "KW", currency: "KWD" };
const EG = { country: "EG", currency: "EGP" };

export const FAMILIES: Family[] = [
  {
    code: "sa", name: "Saudi family (Riyadh)", tz: "Asia/Riyadh",
    notes: "full family: father admin, mother, adult daughter, son in the USA, child 8, grandma without account",
    members: [
      {
        role: "father", admin: true, ...SA, monthlyBudget: 10000, birthYear: 1976,
        obligations: [
          { key: "rent", title: "إيجار الفيلا", amount: 3500, kind: "rent", due_day: 1 },
          { key: "elec", title: "فاتورة الكهرباء", amount: 400, kind: "utility", due_day: 12 },
          { key: "water", title: "فاتورة المياه", amount: 120, kind: "utility", due_day: 15 },
          { key: "tabby", title: "قسط تابي", amount: 450, kind: "installment", due_day: 5, provider: "تابي", total_installments: 6 },
          { key: "tamara", title: "قسط تمارا", amount: 300, kind: "installment", due_day: 20, provider: "تمارة", total_installments: 4 },
        ],
        txns: [
          { key: "fuel", title: "بنزين", amount: 150, category: "مواصلات" },
          { key: "resto", title: "عشاء مطعم", amount: 320, category: "مطاعم" },
          { key: "groc", title: "بقالة الأسبوع", amount: 610, category: "بقالة" },
          { key: "driver", title: "راتب السائق", amount: 1500, category: "أخرى" },
        ],
        cars: ["سيارة العيلة (تويوتا)"],
        persons: [
          { key: "grandma", name: "جدتي", relation: "grandmother", age: 74 },
          { key: "driver", name: "السائق", relation: "other", age: 40 },
        ],
        medicines: [{ key: "metformin", name: "ميتفورمين", dosage: "500 ملغ", times: "08:00,20:00", perDay: 2, qty: 60, unit: "حبة", forPerson: "جدتي" }],
        appts: [
          { key: "grandma_dr", title: "موعد دكتور السكر لجدتي", kind: "medical", weekday: 5, hhmm: "16:00", forPerson: "جدتي" },
          { key: "child_dentist", title: "موعد أسنان الصغير", kind: "medical", weekday: 5, hhmm: "16:00", forPerson: "الصغير" },
        ],
        chores: [], // chores come from the child's own spec below (assigned by father)
        allowanceFromAdmin: 0,
      },
      {
        role: "mother", ...SA, birthYear: 1980,
        pantry: [
          { key: "rice", name: "رز", qty: 1, unit: "كيلو", category: "البقالة" },
          { key: "oil", name: "زيت", qty: 0.3, unit: "لتر", category: "البقالة" },
          { key: "milk", name: "حليب", qty: 1, unit: "لتر", category: "الألبان" },
          { key: "sugar", name: "سكر", qty: 0.2, unit: "كيلو", category: "البقالة" },
          { key: "eggs", name: "بيض", qty: 2, unit: "حبة", category: "الألبان" },
          { key: "flour", name: "دقيق", qty: 3, unit: "كيلو", category: "البقالة" },
        ],
        shopping: [
          { key: "s_oil", name: "زيت", qty: 2, price: 18, priority: "high" },
          { key: "s_sugar", name: "سكر", qty: 2, price: 9, priority: "medium" },
          { key: "s_eggs", name: "بيض", qty: 30, price: 22, priority: "high" },
        ],
        medicines: [{ key: "vitd", name: "فيتامين د", dosage: "1000 وحدة", times: "09:00", perDay: 1, qty: 20, unit: "حبة" }],
        tastes: [{ item: "بامية", liked: false }, { item: "كبسة", liked: true }],
      },
      {
        role: "daughter", ...SA, birthYear: 2001,
        txns: [
          { key: "coffee", title: "قهوة", amount: 28, category: "مطاعم" },
          { key: "clothes", title: "ملابس", amount: 240, category: "ملابس" },
        ],
        appts: [{ key: "work_mtg", title: "اجتماع الشغل", kind: "work", weekday: 3, hhmm: "10:00" }],
      },
      {
        role: "son", country: "US", currency: "USD", birthYear: 2003,
        txns: [{ key: "rent_us", title: "إيجار السكن الجامعي", amount: 450, category: "إيجار" }],
        appts: [{ key: "adv", title: "لقاء المشرف الأكاديمي", kind: "personal", weekday: 2, hhmm: "14:00" }],
        // allowance from father: see allowanceFromAdmin on the receiving member
        allowanceFromAdmin: 500,
      },
      {
        role: "child", ...SA, asChild: true, birthYear: 2018,
        chores: [
          { key: "toys", title: "ترتيب الألعاب", minutes: 10 },
          { key: "plates", title: "رفع الصحون", minutes: 5 },
        ],
      },
    ],
  },
  {
    code: "ae", name: "UAE working couple + teen (Dubai)", tz: "Asia/Dubai",
    notes: "nanny cost, school fees obligation",
    members: [
      {
        role: "husband", admin: true, ...AE, monthlyBudget: 20000, birthYear: 1985,
        obligations: [
          { key: "rent", title: "إيجار الشقة", amount: 7000, kind: "rent", due_day: 1 },
          { key: "nanny", title: "راتب المربية", amount: 2500, kind: "other", due_day: 28 },
          { key: "school", title: "رسوم المدرسة", amount: 3200, kind: "tuition", due_day: 10, recurrence: "quarterly" },
        ],
        txns: [{ key: "groc", title: "سوبرماركت", amount: 450, category: "بقالة" }],
      },
      { role: "wife", ...AE, birthYear: 1987, txns: [{ key: "salon", title: "صالون", amount: 220, category: "أخرى" }] },
      { role: "teen", ...AE, asChild: true, birthYear: 2011, chores: [{ key: "room", title: "ترتيب الغرفة", minutes: 15 }] },
    ],
  },
  {
    code: "kw", name: "Kuwait (3-decimal KWD)", tz: "Asia/Kuwait",
    notes: "grandfather without account with heart medicine; amounts with 3 decimals to test rounding",
    members: [
      {
        role: "father", admin: true, ...KW, monthlyBudget: 1200.5, birthYear: 1978,
        obligations: [{ key: "rent", title: "إيجار", amount: 350.125, kind: "rent", due_day: 1 }],
        txns: [{ key: "groc", title: "جمعية", amount: 12.345, category: "بقالة" }, { key: "fuel", title: "بنزين", amount: 3.5, category: "مواصلات" }],
        persons: [{ key: "grandpa", name: "جدي", relation: "grandfather", age: 78 }],
        medicines: [{ key: "bisoprolol", name: "بيسوبرولول", dosage: "5 ملغ", times: "08:00", perDay: 1, qty: 30, unit: "حبة", forPerson: "جدي" }],
      },
      { role: "mother", ...KW, birthYear: 1981, shopping: [{ key: "s_milk", name: "حليب", qty: 2, price: 0.75, priority: "medium" }] },
    ],
  },
  {
    code: "qa", name: "Qatar single expat", tz: "Asia/Qatar", notes: "salary, rent, remittance",
    members: [{
      role: "expat", admin: true, country: "QA", currency: "QAR", monthlyBudget: 6000, birthYear: 1990,
      obligations: [{ key: "rent", title: "إيجار", amount: 2800, kind: "rent", due_day: 1 }],
      txns: [
        { key: "salary", title: "راتب", amount: 9000, txn_kind: "income", category: "راتب" },
        { key: "remit", title: "تحويل لأهلي بره", amount: 1500, category: "تحويلات" },
      ],
    }],
  },
  {
    code: "bh", name: "Bahrain single expat (3-decimal BHD)", tz: "Asia/Bahrain", notes: "salary, rent, remittance",
    members: [{
      role: "expat", admin: true, country: "BH", currency: "BHD", monthlyBudget: 700.5, birthYear: 1990,
      obligations: [{ key: "rent", title: "إيجار", amount: 220.5, kind: "rent", due_day: 1 }],
      txns: [
        { key: "salary", title: "راتب", amount: 850.125, txn_kind: "income", category: "راتب" },
        { key: "remit", title: "تحويل لأهلي بره", amount: 120.375, category: "تحويلات" },
      ],
    }],
  },
  {
    code: "om", name: "Oman single expat (3-decimal OMR)", tz: "Asia/Muscat", notes: "salary, rent, remittance",
    members: [{
      role: "expat", admin: true, country: "OM", currency: "OMR", monthlyBudget: 500.5, birthYear: 1990,
      obligations: [{ key: "rent", title: "إيجار", amount: 180.5, kind: "rent", due_day: 1 }],
      txns: [
        { key: "salary", title: "راتب", amount: 650.125, txn_kind: "income", category: "راتب" },
        { key: "remit", title: "تحويل لأهلي بره", amount: 90.375, category: "تحويلات" },
      ],
    }],
  },
  {
    code: "eg", name: "Egypt family of 4 (Cairo)", tz: "Africa/Cairo", notes: "Fawry bills, school",
    members: [
      {
        role: "father", admin: true, ...EG, monthlyBudget: 18000, birthYear: 1983,
        obligations: [
          { key: "elec", title: "فاتورة الكهرباء (فوري)", amount: 650, kind: "utility", due_day: 10 },
          { key: "gas", title: "فاتورة الغاز (فوري)", amount: 180, kind: "utility", due_day: 14 },
          { key: "net", title: "إنترنت المنزل (فوري)", amount: 330, kind: "utility", due_day: 18 },
          { key: "school", title: "مصاريف المدرسة", amount: 4500, kind: "tuition", due_day: 1, recurrence: "quarterly" },
        ],
        txns: [{ key: "groc", title: "سوبر ماركت", amount: 1200, category: "بقالة" }],
      },
      {
        role: "mother", ...EG, birthYear: 1986,
        pantry: [{ key: "rice", name: "رز", qty: 0.5, unit: "كيلو", category: "البقالة" }, { key: "oil", name: "زيت", qty: 1, unit: "لتر", category: "البقالة" }],
      },
      { role: "kid12", ...EG, asChild: true, birthYear: 2014, chores: [{ key: "bin", title: "نزول الزبالة", minutes: 5 }] },
      { role: "kid7", ...EG, asChild: true, birthYear: 2019, chores: [{ key: "toys", title: "ترتيب الألعاب", minutes: 10 }] },
    ],
  },
  {
    code: "tr_eg", name: "Egyptian in Istanbul + Turkish wife", tz: "Europe/Istanbul",
    notes: "mixed currencies: remittance to parents in EGP; wife app language tr (no server-side per-user language)",
    members: [
      {
        role: "husband", admin: true, country: "TR", currency: "TRY", monthlyBudget: 60000, birthYear: 1988,
        obligations: [{ key: "rent", title: "إيجار الشقة", amount: 25000, kind: "rent", due_day: 1 }],
        txns: [
          { key: "salary", title: "maaş", amount: 70000, txn_kind: "income", category: "راتب" },
          { key: "remit_egp", title: "تحويل لأهلي في مصر", amount: 5000, category: "تحويلات", currency: "EGP" },
        ],
      },
      { role: "wife", country: "TR", currency: "TRY", birthYear: 1991, txns: [{ key: "market", title: "market alışverişi", amount: 950, category: "بقالة" }] },
    ],
  },
];
