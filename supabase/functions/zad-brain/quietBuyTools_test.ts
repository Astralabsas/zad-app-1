import { assert, assertEquals } from "jsr:@std/assert@1";
import { BUY_TALK_INTENT, buyTalkEnabled, moneyFrom, QUIET_REASON_INTENT, sendsFromRows } from "./quietBuyTools.ts";

Deno.test("buy talk flag off by default", () => {
  Deno.env.delete("ZAD_BUY_TALK");
  assert(!buyTalkEnabled());
  Deno.env.set("ZAD_BUY_TALK", "1");
  assert(buyTalkEnabled());
  Deno.env.delete("ZAD_BUY_TALK");
});
Deno.test("intents", () => {
  assert(QUIET_REASON_INTENT.test("ليه ماقولتليش عن الفاتورة"));
  assert(QUIET_REASON_INTENT.test("ما وصلنيش تنبيه"));
  assert(!QUIET_REASON_INTENT.test("اشتريت لبن"));
  assert(BUY_TALK_INTENT.test("بفكر اشتري غسالة بـ ٨٠٠٠"));
  assert(!BUY_TALK_INTENT.test("اشتريت غسالة"));
  for (const m of ["أبغى أشتري جوال", "أقدر أشتري عربية؟", "نجيب تلاجة جديدة؟", "الساعة دي تستاهل؟ غالي؟", "أشتري اللابتوب ولا لا"]) {
    assert(BUY_TALK_INTENT.test(m), m);
  }
  for (const m of ["دفعت الفاتورة", "كم الساعة؟", "جبت العيش"]) assert(!BUY_TALK_INTENT.test(m), m);
});
Deno.test("rows and money map", () => {
  const s = sendsFromRows([{ sent_at: "2026-12-15T09:00:00Z", title: "x", held: null, critical: true }, { sent_at: "bad", title: null, held: false, critical: false }]);
  assertEquals(s, [{ at: "2026-12-15T09:00:00Z", title: "x", held: false, critical: true, priority: "high" }]);
  assertEquals(moneyFrom(1000, { income: 5000, spend: 4200 }), { free: 1000, monthlySaving: 800, emergencyMin: 0 });
  assertEquals(moneyFrom(1000, null)?.monthlySaving, 0);
  assertEquals(moneyFrom(undefined, null), null);
});
