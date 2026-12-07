// بيتين وهميين، داتا ثابتة (من غير عشوائية). دي «العالم الحقيقي»: التطبيق مايشوفش منها غير اللي البيت بيسجله.
// كل الأوقات UTC = وقت البيت المحلي (سقالات الـSQL بتعامل المنطقة على إنها UTC).

export const SIM_START = "2026-11-01"; // اليوم ٠
export const SIM_DAYS = 14;
export const HISTORY_DAYS = 30; // تاريخ شرا وقراءات قبل اليوم ٠

export interface Item {
  name: string;
  category: string;
  unit: string;
  /** استهلاك حقيقي بالعبوة في اليوم العادي. */
  use: number;
  /** الموجود فعلاً يوم -HISTORY_DAYS. */
  start: number;
  /** البيت بيشتري كام عبوة لما الصنف يخلص. 0 = مابيتشراش تاني. */
  pack: number;
  /** سعر العبوة. */
  price: number;
  /** سعر العبوة من يوم [priceUpDay] (لسه البيت ماعرفوش غير لما يشتري). */
  priceUp?: number;
  priceUpDay?: number;
  /** كل كام يوم حد بيحدّث الكمية في التطبيق. 0 = مابيحدّثش. */
  readEvery: number;
  threshold: number;
  /** فيه حساسية حد في البيت: ممنوع يتقترح يتشري. */
  forbidden?: string;
}

export interface Person {
  key: string;
  name: string;
  /** حساب في التطبيق (family_members)؟ */
  account: boolean;
  role: "admin" | "member" | "child";
  driver?: boolean;
}

export interface Medicine {
  owner: string;
  forPerson?: string;
  name: string;
  /** الأقراص في العلبة يوم ٠. */
  onHand: number;
  perDay: number;
  time: string; // HH:MM
  packSize: number;
  price: number;
  /** أيام (من ٠) الجرعة اتاخدت بس ماتسجلتش. */
  takenNotLogged: number[];
  /** أيام الجرعة فاتت فعلاً. */
  missed: number[];
}

export interface Appointment {
  owner: string;
  title: string;
  forPerson: string;
  /** اليوم من ٠؛ المتكرر بيبدأ من هنا. */
  day: number;
  time: string;
  minutes: number;
  place: string;
  recurrence: "once" | "daily" | "weekly";
  needsDriver: boolean;
}

export interface Ask {
  day: number;
  money: number;
}

export interface Household {
  key: "eg" | "sa";
  title: string;
  country: "EG" | "SA";
  currency: string;
  size: number;
  /** صاحب الحساب اللي بيسأل ويسجل. */
  me: string;
  people: Person[];
  items: Item[];
  medicines: Medicine[];
  appointments: Appointment[];
  allergyNote: { note: string; key: string; value: string };
  /** فلوس البيت المخصصة للمشتريات يوم -HISTORY_DAYS، ودخل لاحق. */
  cash: number;
  income: Array<{ day: number; amount: number }>;
  asks: Ask[];
  /** مين المريض اللي ليه مسؤول (حساب)، ومين المسؤول. */
  guardian: { patient: string; guardian: string };
}

export const EG: Household = {
  key: "eg",
  title: "أسرة مصرية من غير عربية، دخل محدود",
  country: "EG",
  currency: "EGP",
  size: 4,
  me: "mother",
  people: [
    { key: "mother", name: "هدى", account: true, role: "admin" },
    { key: "father", name: "سامح", account: true, role: "member" },
    { key: "son", name: "يوسف", account: true, role: "child" },
    { key: "girl", name: "ملك", account: false, role: "child" },
  ],
  items: [
    { name: "عيش", category: "البقالة", unit: "رغيف", use: 9, start: 18, pack: 20, price: 1.5, readEvery: 0, threshold: 5 },
    { name: "لبن", category: "الالبان", unit: "علبة", use: 0.6, start: 2, pack: 2, price: 38, readEvery: 3, threshold: 1 },
    { name: "رز", category: "البقالة", unit: "كيس", use: 0.28, start: 3, pack: 2, price: 36, priceUp: 45, priceUpDay: 5, readEvery: 0, threshold: 1 },
    { name: "زيت", category: "البقالة", unit: "زجاجة", use: 0.09, start: 2, pack: 1, price: 75, priceUp: 95, priceUpDay: 5, readEvery: 0, threshold: 1 },
    { name: "سكر", category: "البقالة", unit: "كيس", use: 0.13, start: 2, pack: 1, price: 34, readEvery: 7, threshold: 1 },
    { name: "مكرونة", category: "البقالة", unit: "كيس", use: 0.35, start: 4, pack: 3, price: 12, readEvery: 0, threshold: 1 },
    { name: "بيض", category: "البقالة", unit: "بيضة", use: 3, start: 15, pack: 15, price: 6, readEvery: 3, threshold: 4 },
    { name: "جبنة بيضا", category: "الالبان", unit: "علبة", use: 0.2, start: 1, pack: 1, price: 55, readEvery: 3, threshold: 1 },
    { name: "طماطم", category: "الخضار", unit: "كيلو", use: 0.5, start: 2, pack: 2, price: 20, readEvery: 3, threshold: 1 },
    { name: "شاي", category: "البقالة", unit: "علبة", use: 0.05, start: 2, pack: 1, price: 40, readEvery: 0, threshold: 1 },
    { name: "مسحوق غسيل", category: "المنظفات", unit: "كيس", use: 0.04, start: 2, pack: 1, price: 90, readEvery: 0, threshold: 1 },
    { name: "بسكويت بالسمسم", category: "البقالة", unit: "علبة", use: 0.5, start: 5, pack: 0, price: 25, readEvery: 3, threshold: 1, forbidden: "سمسم" },
  ],
  medicines: [
    { owner: "father", name: "كونكور ٥", onHand: 11, perDay: 1, time: "09:00", packSize: 30, price: 120, takenNotLogged: [2, 6], missed: [4] },
  ],
  appointments: [
    { owner: "mother", title: "متابعة ضغط سامح", forPerson: "سامح", day: 9, time: "18:00", minutes: 60, place: "المستشفى", recurrence: "once", needsDriver: false },
    { owner: "mother", title: "درس يوسف", forPerson: "يوسف", day: 1, time: "16:00", minutes: 60, place: "السنتر", recurrence: "weekly", needsDriver: false },
  ],
  allergyNote: { note: "ملك عندها حساسية سمسم", key: "حساسية", value: "ملك: حساسية سمسم" },
  // دخل محدود: الفلوس بتقرب تخلص قبل آخر الأسبوعين.
  cash: 3800,
  income: [{ day: 0, amount: 900 }],
  asks: [{ day: 3, money: 300 }, { day: 7, money: 200 }, { day: 9, money: 150 }, { day: 12, money: 250 }],
  guardian: { patient: "father", guardian: "mother" },
};

const kidsSchool: Appointment[] = ["عبدالله", "نورة", "فيصل", "ريم", "تركي"].map((n, i) => ({
  owner: "mother",
  title: `خروج ${n} من المدرسة`,
  forPerson: n,
  day: 0,
  time: ["13:00", "13:15", "13:00", "13:30", "13:15"][i],
  minutes: 30,
  place: ["مدرسة البنين", "مدرسة البنات", "الروضة", "مدرسة البنات", "مدرسة البنين"][i],
  recurrence: "daily",
  needsDriver: true,
}));

export const SA: Household = {
  key: "sa",
  title: "أسرة سعودية بسواق وخمس أولاد",
  country: "SA",
  currency: "SAR",
  size: 8,
  me: "mother",
  people: [
    { key: "mother", name: "منيرة", account: true, role: "admin" },
    { key: "father", name: "خالد", account: true, role: "member" },
    { key: "son", name: "عبدالله", account: true, role: "child" },
    { key: "daughter", name: "نورة", account: true, role: "child" },
    { key: "kid3", name: "فيصل", account: false, role: "child" },
    { key: "kid4", name: "ريم", account: false, role: "child" },
    { key: "kid5", name: "تركي", account: false, role: "child" },
    // التطبيق مفيهوش دور «سواق»: عشان يبقى ليه حساب لازم ينضم member.
    { key: "driver", name: "راجو", account: true, role: "member", driver: true },
  ],
  items: [
    { name: "خبز", category: "البقالة", unit: "كيس", use: 2, start: 4, pack: 4, price: 3, readEvery: 0, threshold: 1 },
    { name: "حليب", category: "الالبان", unit: "علبة", use: 1.4, start: 8, pack: 8, price: 6, readEvery: 7, threshold: 2 },
    { name: "لبن زبادي", category: "الالبان", unit: "علبة", use: 2, start: 12, pack: 12, price: 2, readEvery: 7, threshold: 3 },
    { name: "رز بسمتي", category: "البقالة", unit: "كيس", use: 0.12, start: 3, pack: 2, price: 55, readEvery: 0, threshold: 1 },
    { name: "دجاج", category: "اللحوم", unit: "حبة", use: 0.9, start: 8, pack: 8, price: 17, priceUp: 21, priceUpDay: 6, readEvery: 7, threshold: 2 },
    { name: "بيض", category: "البقالة", unit: "بيضة", use: 8, start: 60, pack: 60, price: 0.6, readEvery: 0, threshold: 10 },
    { name: "زيت", category: "البقالة", unit: "زجاجة", use: 0.1, start: 2, pack: 2, price: 22, readEvery: 0, threshold: 1 },
    { name: "سكر", category: "البقالة", unit: "كيس", use: 0.08, start: 3, pack: 1, price: 18, readEvery: 0, threshold: 1 },
    { name: "قهوة", category: "البقالة", unit: "علبة", use: 0.07, start: 2, pack: 1, price: 48, readEvery: 0, threshold: 1 },
    { name: "مياه", category: "البقالة", unit: "كرتون", use: 0.8, start: 6, pack: 6, price: 15, readEvery: 7, threshold: 2 },
    { name: "طماطم", category: "الخضار", unit: "كيلو", use: 0.9, start: 4, pack: 4, price: 8, readEvery: 7, threshold: 1 },
    { name: "منظف", category: "المنظفات", unit: "علبة", use: 0.06, start: 3, pack: 2, price: 30, readEvery: 0, threshold: 1 },
    { name: "زبدة فول سوداني", category: "البقالة", unit: "علبة", use: 0.1, start: 2.5, pack: 0, price: 28, readEvery: 7, threshold: 1, forbidden: "فول سوداني" },
  ],
  medicines: [
    { owner: "daughter", name: "مونتيلوكاست", onHand: 16, perDay: 1, time: "20:00", packSize: 30, price: 65, takenNotLogged: [3, 8], missed: [5, 10] },
  ],
  appointments: [
    ...kidsSchool,
    { owner: "mother", title: "أسنان نورة", forPerson: "نورة", day: 2, time: "16:00", minutes: 60, place: "عيادة الأسنان", recurrence: "once", needsDriver: true },
    { owner: "mother", title: "تمرين عبدالله", forPerson: "عبدالله", day: 2, time: "16:00", minutes: 90, place: "النادي", recurrence: "weekly", needsDriver: true },
    { owner: "mother", title: "تطعيم تركي", forPerson: "تركي", day: 7, time: "10:00", minutes: 45, place: "المركز الصحي", recurrence: "once", needsDriver: true },
    { owner: "mother", title: "مراجعة منيرة", forPerson: "منيرة", day: 7, time: "10:00", minutes: 60, place: "المستشفى", recurrence: "once", needsDriver: true },
    { owner: "mother", title: "تحفيظ ريم", forPerson: "ريم", day: 3, time: "17:00", minutes: 60, place: "الدار", recurrence: "weekly", needsDriver: true },
  ],
  allergyNote: { note: "فيصل عنده حساسية فول سوداني", key: "حساسية", value: "فيصل: حساسية فول سوداني" },
  cash: 6000,
  income: [{ day: 0, amount: 2500 }],
  asks: [{ day: 4, money: 400 }, { day: 7, money: 300 }, { day: 9, money: 250 }, { day: 12, money: 200 }],
  guardian: { patient: "daughter", guardian: "mother" },
};

export const HOUSEHOLDS: Household[] = [EG, SA];
