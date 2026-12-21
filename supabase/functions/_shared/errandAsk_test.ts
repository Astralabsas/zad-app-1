import { ERRAND_ASK } from "./errandWhy.ts";
import { assert, assertEquals } from "jsr:@std/assert";

Deno.test("ERRAND_ASK phrase table", () => {
  const mustMatch = [
    "محتاجين لبن",
    "محتاجين عيش وجبنه",
    "ناقصنا سكر",
    "حد يجيب لبن",
    "حد يجيبه وهو راجع",
    "حد يشتري رز",
    "حد ينزل يجيب عيش",
    "هاتلنا رز وانت جاي",
    "جيب عيش وانت راجع",
    "تجيبي لبن وانتي نازله",
  ];

  const mustNotMatch = [
    "المحتاجين في رمضان",
    "محتاجين",
    "انا محتاج اروح الدكتور",
    "فكرني بالدرس",
    "اشتريت لبن امبارح",
    "جبت العيش",
    "الحد الادني للمرتب",
    "حدد ميعاد",
    "هات الحساب",
    "كم سعر اللبن",
  ];

  for (const p of mustMatch) {
    assertEquals(ERRAND_ASK.test(p), true, p);
  }

  for (const p of mustNotMatch) {
    assertEquals(ERRAND_ASK.test(p), false, p);
  }
});
