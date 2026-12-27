// P2.8 e2e: موجز الصبح لكل فرد على Postgres + PostgREST حقيقيين (مش fake client): runFamilyDigest بقراياتها وحجز السجل.
// التشغيل: run_family_digest_e2e.sh. مش الحي أبداً. آخر سطر لازم يبقى `e2e: all checks passed`.
import { createClient } from "jsr:@supabase/supabase-js@2";
import {
  DEFAULT_DIGEST_BUDGET,
  familyDigestEnabled,
  FAMILY_DIGEST_FLAG,
  runFamilyDigest,
} from "../../functions/zad-brain/familyDigestWiring.ts";

// PostgREST لوحده بيخدم من الجذر، وsupabase-js بيكلم /rest/v1.
const sb = createClient(Deno.env.get("E2E_URL")!, Deno.env.get("E2E_KEY")!, {
  auth: { persistSession: false },
  global: { fetch: (u: RequestInfo | URL, i?: RequestInit) => fetch(String(u).replace("/rest/v1", ""), i) },
});
let failed = 0;
const check = (ok: boolean, what: string, extra: unknown = "") => {
  console.log(`${ok ? "PASS" : "FAIL"}  ${what}`, extra === "" ? "" : JSON.stringify(extra));
  if (!ok) failed++;
};
const must = async <T>(p: PromiseLike<{ error: unknown; data: T }>, what: string): Promise<T> => {
  const r = await p;
  if (r.error) throw new Error(`seed failed (${what}): ${JSON.stringify(r.error)}`);
  return r.data;
};

const DAD = "a0000000-0000-0000-0000-000000000001"; // admin = ولي الأمر
const MOM = "a0000000-0000-0000-0000-000000000002"; // بالغة، من غير أي موافقة ليها
const UNCLE = "a0000000-0000-0000-0000-000000000003"; // بالغ، الطفلة وافقت يشوف مهامها
const KID = "a0000000-0000-0000-0000-000000000004"; // role=child
const SOLO = "b0000000-0000-0000-0000-000000000001"; // عيلة لوحده
const F1 = "f1000000-0000-0000-0000-000000000001";
const F2 = "f2000000-0000-0000-0000-000000000001";
const M = (n: number) => `e0000000-0000-0000-0000-00000000000${n}`; // family_members.id
const YESTERDAY = "2026-11-28", TOMORROW = "2026-11-30";
const NOW = new Date("2026-11-29T05:10:00Z");

await must(sb.from("family_groups").insert([{ id: F1, invite_code: "F1" }, { id: F2, invite_code: "F2" }]), "groups");
await must(sb.from("family_members").insert([
  { id: M(1), family_id: F1, user_id: DAD, role: "admin", alias: "بابا" },
  { id: M(2), family_id: F1, user_id: MOM, role: "member", alias: "ماما" },
  { id: M(3), family_id: F1, user_id: UNCLE, role: "member", alias: "عمو" },
  { id: M(4), family_id: F1, user_id: KID, role: "child", alias: "سلمى" },
  { id: M(5), family_id: F2, user_id: SOLO, role: "admin", alias: "لوحده" },
]), "members");
const chore = (family_id: string, assigned_to: string, title: string, due_date: string, is_completed = false) =>
  ({ family_id, assigned_to, title, due_date, is_completed });
await must(sb.from("family_chores").insert([
  chore(F1, M(4), "ترتيب الأوضة", YESTERDAY), // الطفلة، متأخرة
  chore(F1, M(4), "مذاكرة بكرة", TOMORROW), // لسه ماجاش معادها
  chore(F1, M(2), "الغسيل", YESTERDAY), // ماما
  chore(F1, M(2), "خلصت قبل كده", YESTERDAY, true),
  chore(F1, M(1), "فاتورة النور", YESTERDAY), // بابا: ٣ مهام متأخرة + مهمة الطفلة + دواه = أكتر من الميزانية
  chore(F1, M(1), "تصليح الباب", YESTERDAY),
  chore(F1, M(1), "مشوار البنك", YESTERDAY),
  chore(F2, M(5), "مهمة الوحيد", YESTERDAY),
]), "chores");
const med = (user_id: string, name: string, remaining_quantity: number, is_private = false) =>
  ({ user_id, name, remaining_quantity, daily_dose_count: 1, units_per_dose: 1, is_private });
await must(sb.from("zad_pharmacy_items").insert([
  med(MOM, "دوا الضغط", 2, true), // خاص: البالغين التانيين مايشوفوهوش
  med(DAD, "فيتامين", 2), // مفتوح للبالغين
  med(DAD, "كتير", 90), // مش قرب يخلص
  med(KID, "دوا الكحة", 1), // حرج، وبتاع قاصر: محتاج موافقة، ومفيش
  med(SOLO, "دوا الوحيد", 1),
]), "pharmacy");
const share = (owner_id: string, viewer_id: string, scope: string, status: string) =>
  ({ family_id: F1, owner_id, viewer_id, scope, status });
await must(sb.from("zad_family_shares").insert([
  share(KID, UNCLE, "tasks", "granted"), // الوحيدة اللي بتفتح مهام الطفلة لحد غير ولي الأمر
  share(MOM, DAD, "tasks", "pending"), // لسه مارُدّش عليها: مش موافقة
  share(KID, MOM, "tasks", "revoked"), // اتلغت: مش موافقة
  share(KID, MOM, "medicines", "declined"), // اتّرفضت: مش موافقة
  share(UNCLE, MOM, "tasks", "granted"), // موافقة لماما على مهام عمو، مش على الطفلة
]), "shares");

const pushed: Array<{ userId: string; title: string; body: string }> = [];
const push = (userId: string, title: string, body: string) => {
  pushed.push({ userId, title, body });
  return Promise.resolve("sent");
};
const lines = (u: string) =>
  (pushed.filter((p) => p.userId === u).at(-1)?.body ?? "").split("\n").filter(Boolean);
const sameLines = (got: string[], want: string[]) => JSON.stringify([...got].sort()) === JSON.stringify([...want].sort());
const logRows = async () => (await must(sb.from("zad_family_digest_log").select("user_id,digest_date,item_ids,status,title,body"), "log")) as Array<
  { user_id: string; digest_date: string; item_ids: string[]; status: string | null; title: string | null; body: string | null }
>;

// ٠) الفلاج مقفول افتراضياً.
check(FAMILY_DIGEST_FLAG === "ZAD_FAMILY_DIGEST", "flag name");
check(!familyDigestEnabled(() => undefined) && !familyDigestEnabled(() => "") && !familyDigestEnabled(() => "0"), "flag closed by default");
check(familyDigestEnabled(() => "on"), "flag opens on 'on'");

// ١) أول تشغيلة.
const s1 = await runFamilyDigest(sb, push, NOW);
check(s1.families === 1 && s1.recipients === 4 && s1.sent === 4 && s1.skipped === 0, "run 1: summary (1 family, 4 recipients, 4 sent)", s1);
check(sameLines([...new Set(pushed.map((p) => p.userId))], [DAD, MOM, UNCLE, KID]), "run 1: exactly the 4 family accounts, never the solo one", pushed.map((p) => p.userId));
check(pushed.every((p) => p.title === "صباح الخير من البيت"), "run 1: title");

// الطفلة: مهمتها المتأخرة بس. مفيش دواها (القاصر مايشوفش صيدلية) ولا مهمة بكرة.
check(sameLines(lines(KID), ["• مهمة عليك: ترتيب الأوضة"]), "kid: only her own overdue chore", lines(KID));
// ماما: مهمتها + دواها الخاص + فيتامين بابا (مفتوح). مهمة الطفلة لأن الموافقة اتلغت، ودوا الطفلة لأن الرفض.
check(
  sameLines(lines(MOM), ["• مهمة عليك: الغسيل", "• دوا عليك: دوا الضغط باقي منه 2 يوم", "• دوا عند بابا: فيتامين باقي منه 2 يوم"]),
  "mom: own chore + own private med + dad's open med; no child item (revoked/declined shares)",
  lines(MOM),
);
// عمو: مهمة الطفلة (موافقة granted عليه هو) + فيتامين بابا. لا مهمة ماما ولا دواها الخاص، ولا دوا الطفلة.
check(
  sameLines(lines(UNCLE), ["• مهمة عند سلمى: ترتيب الأوضة", "• دوا عند بابا: فيتامين باقي منه 2 يوم"]),
  "uncle: child chore only via HIS grant + dad's open med; not mom's chore/private med nor child's med",
  lines(UNCLE),
);
// بابا: ٥ بنود تقدر تظهر له، الميزانية بتقصّها لـ٣، ومفيش حاجة من اللي مخفي عنه.
const dad = lines(DAD);
const dadAllowed = ["مهمة عليك: فاتورة النور", "مهمة عليك: تصليح الباب", "مهمة عليك: مشوار البنك", "مهمة عند سلمى: ترتيب الأوضة", "دوا عليك: فيتامين باقي منه 2 يوم"].map((l) => `• ${l}`);
check(dad.length === DEFAULT_DIGEST_BUDGET && dad.every((l) => dadAllowed.includes(l)), "dad: capped at the attention budget (3), only allowed items", dad);
check(!pushed.some((p) => p.userId === DAD && /الغسيل|دوا الضغط|الكحة/.test(p.body)), "dad: never mom's chore (pending share) / private med / child's med");
// ميزانية: مفيش حد عدّاها، والبند الحرج (دوا الطفلة) مادخلش لأي حد.
check(pushed.every((p) => p.body.split("\n").length <= DEFAULT_DIGEST_BUDGET), "no digest exceeds the budget", pushed.map((p) => p.body.split("\n").length));
check(!pushed.some((p) => p.body.includes("الكحة")), "child's critical medicine reaches no adult without a medicines grant");
check(!pushed.some((p) => p.body.includes("مذاكرة") || p.body.includes("خلصت قبل كده") || p.body.includes("الوحيد") || p.body.includes("كتير")),
  "future / completed chores, solo family and far-from-empty meds are not items");

// السجل: صف لكل فرد، والحالة اتحدّثت بعد الإرسال.
const l1 = await logRows();
check(l1.length === 4 && l1.every((r) => r.status === "sent" && r.digest_date === "2026-11-29" && r.item_ids.length > 0), "log: one row per recipient, status=sent, item_ids filled", l1);
check(!l1.some((r) => r.user_id === SOLO), "log: no row for the solo account");
check(l1.every((r) => pushed.some((p) => p.userId === r.user_id && p.title === r.title && p.body === r.body)), "log: title and body stored as pushed");

// ٢) نفس اليوم تاني: مفيش إرسال، ولا صفوف جديدة.
const before = pushed.length;
const s2 = await runFamilyDigest(sb, push, new Date("2026-11-29T05:20:00Z"));
check(pushed.length === before && s2.sent === 0 && s2.skipped === 4 && s2.recipients === 4, "run 2 same day: nothing pushed, 4 skipped", s2);
const l2 = await logRows();
check(l2.length === 4 && l2.every((r) => r.status === "sent"), "run 2: log unchanged (4 rows, still sent)", l2.length);

// ٣) يوم تاني: بيتبعت تاني ويتسجل صف جديد لكل فرد.
const s3 = await runFamilyDigest(sb, push, new Date("2026-11-30T05:10:00Z"));
check(s3.sent === 4 && pushed.length === before + 4, "run 3 next day: sent again to all 4", s3);
check((await logRows()).length === 8, "run 3: 8 log rows (one per member per day)");

// ٤) عيلة بحساب واحد: مالهاش موجز، ومفيش قراية لحاجتها.
const solo = await runFamilyDigest(sb, push, new Date("2026-12-05T05:10:00Z"));
check(solo.recipients === 4, "later day still only the 4 family accounts (solo never a recipient)", solo);
check(!pushed.some((p) => p.userId === SOLO), "solo family: nothing ever sent");

if (failed) {
  console.log(`e2e: ${failed} check(s) FAILED`);
  Deno.exit(1);
}
console.log("e2e: all checks passed");
