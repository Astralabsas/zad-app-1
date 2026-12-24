import { assert, assertEquals } from "jsr:@std/assert";
import { asksForId, asksRename, claimsRename, unbackedWriteClaim } from "./specialists.ts";

const ASK = "اكتب أسامي المطبخ بالتركي وادمج المكرر";

Deno.test("claiming a rename or merge with no tool is caught", () => {
  assert(asksRename(ASK));
  for (const r of ["حولنا كل الأسماء ودمجنا المكرر.", "وحدت الأصناف المكررة.", "تم دمج المكرر", "كل الأسماء اتحولت للتركي.", "غيرنا الأسماء."]) {
    assert(claimsRename(r), r);
    assert(unbackedWriteClaim(ASK, r), r);
  }
});

Deno.test("questions, offers and negations are not claims", () => {
  for (const r of ["تحب أوحد الأسماء؟", "دمجت الأصناف؟", "مادمجتش الأصناف.", "مقدرش أغير الأسماء من هنا.", "مفيش أصناف مكررة اتدمجت.", "لم يتم دمج الأصناف."]) {
    assertEquals(claimsRename(r), false, r);
  }
  assertEquals(asksRename("ضيف لبن"), false);
});

Deno.test("asking the customer for an id is caught", () => {
  for (const r of ["ممكن تديني الـ ID بتاع العملية؟", "محتاج رقم المعاملة.", "ابعتلي معرف العملية.", "محتاج transaction_id عشان ألغيها."]) assert(asksForId(r), r);
  for (const r of ["رقم العملية في رسالة البنك 123.", "قولّي اسمها والمبلغ.", "ممكن تقولي معرفش ليه؟", "كلّم البنك وابعت لهم رقم العملية.", "ابعتلهم رقم العملية من الإيصال."]) assertEquals(asksForId(r), false, r);
  assert(asksForId("ابعت لهم الشكوى. وقولي رقم العملية."));
});
