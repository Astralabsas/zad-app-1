import { assertEquals } from "jsr:@std/assert@1";
import { buyTalk } from "./buyTalk.ts";

Deno.test("price zero returns special message", () => {
  const view = buyTalk(0, { free: 100, monthlySaving: 10, emergencyMin: 20 });
  assertEquals(view.verdict, "now");
  assertEquals(view.monthsToSave, null);
  assertEquals(view.afterFree, 100);
  assertEquals(view.lines, ["ده مش محتاج فلوس."]);
});

Deno.test("can buy now, afterFree positive", () => {
  const view = buyTalk(30, { free: 100, monthlySaving: 10, emergencyMin: 20 });
  assertEquals(view.verdict, "now");
  assertEquals(view.afterFree, 70);
  assertEquals(view.lines[0], "لو اشتريته النهارده يفضل معاك ٧٠.");
  assertEquals(view.lines[1], "ويفضل فوق حد الطوارئ (٢٠).");
});

Deno.test("cannot buy now, need to wait, ceil calculation", () => {
  const view = buyTalk(150, { free: 100, monthlySaving: 20, emergencyMin: 30 });
  // afterFree = -50, need wait
  assertEquals(view.verdict, "wait");
  // needed = 150 - (100-30)=80 ; months = ceil(80/20)=4
  assertEquals(view.monthsToSave, 4);
  assertEquals(view.lines[1], "لو حوّشت ٢٠ في الشهر توصله في ٤ شهر.");
});

Deno.test("wait minimum 1 month even if calculation <1", () => {
  const view = buyTalk(105, { free: 100, monthlySaving: 1000, emergencyMin: 10 });
  // afterFree = -5, needed = 105-(100-10)=15, months = ceil(15/1000)=1
  assertEquals(view.verdict, "wait");
  assertEquals(view.monthsToSave, 1);
});

Deno.test("stretch when no monthly saving", () => {
  const view = buyTalk(80, { free: 50, monthlySaving: 0, emergencyMin: 20 });
  assertEquals(view.verdict, "stretch");
  assertEquals(view.lines[1], "مفيش توفير شهري دلوقتي، فالأحسن نأجله أو ندوّر على بديل أرخص.");
});

Deno.test("negative afterFree wording", () => {
  const view = buyTalk(120, { free: 100, monthlySaving: 10, emergencyMin: 20 });
  assertEquals(view.lines[0], "لو اشتريته النهارده هتبقى ناقص ٢٠.");
});

Deno.test("cents precision handling", () => {
  const view = buyTalk(0.3, { free: 0.1, monthlySaving: 0.2, emergencyMin: 0 });
  // price 0.30, free 0.10, afterFree -0.20 => stretch (saving >0 but afterFree<emerg and saving>0 => wait)
  // needed = 0.30-(0.10-0)=0.20, months = ceil(0.20/0.20)=1
  assertEquals(view.verdict, "wait");
  assertEquals(view.monthsToSave, 1);
  // afterFree rounded to -0.20
  assertEquals(view.afterFree, -0.2);
});
