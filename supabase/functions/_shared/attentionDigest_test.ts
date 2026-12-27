import { assertEquals } from "jsr:@std/assert@1";
import { digestLine, HeldItem } from "./attentionDigest.ts";

Deno.test("empty array returns null", () => {
  assertEquals(digestLine([]), null);
});

Deno.test("grouping by topic", () => {
  const items: HeldItem[] = [
    { title: "عرض على الرز", topic: "عروض" },
    { title: "عرض على الزيت", topic: "عروض" },
    { title: "خبر عاجل", topic: "أخبار" },
  ];
  assertEquals(digestLine(items), "فاتك النهارده: عروض، أخبار");
});

Deno.test("dedupe titles", () => {
  const items: HeldItem[] = [
    { title: "عرض على الرز", topic: "عروض" },
    { title: "عرض على الرز", topic: "عروض" },
    { title: "اشتراك نتفليكس" },
  ];
  assertEquals(digestLine(items), "فاتك النهارده: عروض، اشتراك نتفليكس");
});

Deno.test("max overflow with Arabic-Indic count", () => {
  const items: HeldItem[] = [
    { title: "T1", topic: "مجموعة ١" },
    { title: "T2", topic: "مجموعة ٢" },
    { title: "T3", topic: "مجموعة ٣" },
    { title: "T4", topic: "مجموعة ٤" },
    { title: "T5", topic: "مجموعة ٥" },
  ];
  assertEquals(
    digestLine(items, 3),
    "فاتك النهارده: مجموعة ١، مجموعة ٢، مجموعة ٣ و٢ كمان",
  );
});

Deno.test("trim long label with ellipsis", () => {
  const longTitle = "هذا عنوان طويل جدا جدا جدا جدا جدا جدا جدا";
  const items: HeldItem[] = [{ title: longTitle }];
  const expectedLabel = longTitle.slice(0, 30) + "…";
  assertEquals(digestLine(items), `فاتك النهارده: ${expectedLabel}`);
});

Deno.test("order preserved", () => {
  const items: HeldItem[] = [
    { title: "أولا", topic: "الأول" },
    { title: "ثانيا", topic: "الثاني" },
    { title: "ثالثا", topic: "الثالث" },
  ];
  assertEquals(digestLine(items), "فاتك النهارده: الأول، الثاني، الثالث");
});

Deno.test("prompt example test", () => {
  const items: HeldItem[] = [
    { title: "عرض على الرز", topic: "عروض" },
    { title: "عرض على الزيت", topic: "عروض" },
    { title: "اشتراك نتفليكس بكرة" },
  ];
  assertEquals(
    digestLine(items),
    "فاتك النهارده: عروض، اشتراك نتفليكس بكرة",
  );
});
