// A fact the customer only tells is kept (toldFact.ts). The first five are the production sentences; all names made up.
import { assertEquals } from "jsr:@std/assert@1";
import { toldFact } from "./toldFact.ts";
import { rememberSaved } from "../_shared/rememberOutcome.ts";
import { guardReply } from "./guardReplies.ts";
import { FACT_NOT_SAVED_REPLY } from "./toldFact.ts";

const NOT_DONE = "لسه **ماعملتش** ده، ومفيش حاجة اتغيّرت.";

Deno.test("told facts are kept, whatever the model answered", () => {
  for (const m of [
    "على فكرة السباك اللي صلح مطبخنا اسمه رامي وأمين جداً",
    "الميكانيكي بتاع العربية اسمه عم حسن وورشته في مدينة نصر",
    "دكتور أسنان العيلة هو دكتور طارق وعيادته في المعادي",
    "أحسن فرن عيش بلدي في الشارع اسمه فرن البركة",
    "ملحوظة مهمة: حازم ابني عنده حساسية من الفول السوداني",
    // unseen, Egyptian and Gulf
    "البقال اللي تحت البيت اسمه عم سعيد وراجل محترم",
    "بنتي ليلى بتتحسس من البيض",
    "ولدي سلطان عنده حساسية من السمك",
    "تراه الكهربائي حقنا هو أبو فهد",
    "الخياط اللي نتعامل معه اسمه أبو ناصر ومحله في حي النسيم",
    "للعلم أم العيال فيها حساسية من البنسلين",
    "دكتورة الأطفال عيادتها في الدقي جنب المترو",
  ]) assertEquals(toldFact(m, NOT_DONE) !== null, true, m);
});

Deno.test("the opener is not part of the note", () => {
  assertEquals(toldFact("ملحوظة مهمة: حازم ابني عنده حساسية من الفول السوداني", ""), "حازم ابني عنده حساسية من الفول السوداني");
  assertEquals(toldFact("على فكرة السباك اسمه رامي", ""), "السباك اسمه رامي");
});

Deno.test("a claimed «مسجّلها» about his life, or a refused technician, is kept too", () => {
  const m = "بنتي الكبيرة في تالتة إعدادي السنة دي";
  assertEquals(toldFact(m, "تمام، مسجّلها عندي"), m);
  assertEquals(toldFact(m, "ربنا يوفقها"), null);
  assertEquals(toldFact("رامي ده سباك شاطر وأمين", "", true), "رامي ده سباك شاطر وأمين");
});

Deno.test("never a question, an order, money, a reminder, small talk or a secret", () => {
  for (const m of [
    "السباك اسمه ايه؟",
    "وش اسمه الدكتور حقنا",
    "مين السباك اللي اسمه رامي",
    "ضيف لبن",
    "امسح السباك اللي اسمه رامي",
    "ضيف صنف اسمه جبنة رومي",
    "عايز دكتور اسمه طارق",
    "ابي محل اسمه البركة",
    "فكرني أكلم السباك اسمه رامي",
    "عندي ميعاد مع دكتور اسمه طارق بكرة",
    "دفعت للسباك اللي اسمه رامي 200 جنيه",
    "السباك اسمه رامي خد مني ٥٠ ريال",
    "الباسورد بتاع الشبكة اسمه بيتنا",
    "صباح الخير يا زاد",
    "تمام شكرا",
    "الشاي خلص من البيت",
  ]) assertEquals(toldFact(m, "تمام، مسجّلها"), null, m);
});

Deno.test("only a real save counts, and the Gulf customer reads the failure in his words", async () => {
  assertEquals(rememberSaved("remember", "اتحفظت"), true);
  assertEquals(rememberSaved("remember", "دي معلومة حساسة (صحة) — ماحفظتهاش."), false);
  assertEquals((await guardReply(FACT_NOT_SAVED_REPLY, async () => true)).startsWith("للحين"), true);
});
