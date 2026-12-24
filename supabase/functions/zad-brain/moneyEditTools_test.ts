import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { moneyEditTools, shouldWidenTools } from "./specialists.ts";

const BOTH = ["update_transaction", "delete_transaction"];

Deno.test("an edit or delete about money brings both transaction tools", () => {
  assertEquals(moneyEditTools("امسح المصروف الأخير"), BOTH);
  assertEquals(moneyEditTools("عدّل العملية بتاعت القهوة"), BOTH);
  assertEquals(moneyEditTools("احذف الـ٥٠ جنيه"), BOTH);
  assertEquals(moneyEditTools("لا امسحها", "✅ اتسجل مصروف 50 جنيه قهوة"), BOTH);
});

Deno.test("no edit verb, or nothing about money, adds nothing", () => {
  assertEquals(moneyEditTools("صرفت ٥٠ جنيه قهوة"), []);
  assertEquals(moneyEditTools("امسح اللبن من القايمة", "ضفت اللبن لقايمة المشتريات"), []);
});

Deno.test("a reply with no tool for it, or asking for a transaction id, is retried", () => {
  for (
    const reply of [
      "للأسف ما عندي أداة لحذف العملية.",
      "معنديش أداة للتعديل ده.",
      "ابعتلي رقم العملية عشان أمسحها.",
      "محتاج الـID بتاع المعاملة.",
      "ممكن رقم الحركة؟",
    ]
  ) assert(shouldWidenTools(reply), reply);
});

Deno.test("ordinary answers about invoices and operations are left alone", () => {
  for (
    const reply of [
      "رقم الفاتورة 4521 ومعادها يوم ٥.",
      "ممكن رقم الفاتورة عشان أحفظه؟",
      "ابعتلي صورة الفاتورة.",
      "آخر عملية كانت ٥٠ جنيه قهوة.",
    ]
  ) assert(!shouldWidenTools(reply), reply);
});
