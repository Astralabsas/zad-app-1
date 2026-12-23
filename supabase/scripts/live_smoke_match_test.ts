import { assert } from "jsr:@std/assert@1";
import { mentionsAmount } from "./live_smoke_match.ts";

Deno.test("mentionsAmount reads Arabic and Latin digits and separators, and only the exact figure", () => {
  for (const reply of ["صرفت 1,837 جنيه", "صرفت ١٬٨٣٧ جنيه", "صرفت ١٨٣٧.", "1 837 EGP", "المجموع ۱۸۳۷", "1837.00 جنيه"]) {
    assert(mentionsAmount(reply, 1837), reply);
  }
  for (const reply of ["صرفت 837 جنيه", "صرفت 18370", "مصروفك 1,8370", "مش عارف"]) {
    assert(!mentionsAmount(reply, 1837), reply);
  }
  assert(mentionsAmount("مجموع مصروفك ٨٣٧ جنيه و١٠٠", 837));
  assert(mentionsAmount("الإجمالي ٨٣٧٫٥", 837.5));
});
