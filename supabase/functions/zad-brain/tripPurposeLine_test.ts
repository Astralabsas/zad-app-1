import { assertEquals } from "jsr:@std/assert@1";
import { tripPurposeLine } from "./tripPurposeLine.ts";

Deno.test("tripPurposeLine pilgrimage_hajj", () => {
  assertEquals(
    tripPurposeLine("pilgrimage_hajj", "Makkah"),
    "أهلاً بيك في Makkah. لو جاي تحج، أمشي معاك في المناسك خطوة بخطوة؟"
  );
});

Deno.test("tripPurposeLine pilgrimage_umrah", () => {
  assertEquals(
    tripPurposeLine("pilgrimage_umrah", "Makkah"),
    "أهلاً بيك في Makkah. لو جاي عمرة، أمشي معاك في المناسك خطوة بخطوة؟"
  );
});

Deno.test("tripPurposeLine worship_visit", () => {
  assertEquals(
    tripPurposeLine("worship_visit", "Madinah"),
    "أهلاً بيك في Madinah. أجيب لك مواعيد الصلاة وأماكن الزيارة؟"
  );
});

Deno.test("tripPurposeLine leisure", () => {
  assertEquals(
    tripPurposeLine("leisure", "Alexandria"),
    "أهلاً بيك في Alexandria. لو جاي فسحة، أقترح لك أماكن أكل وخروج؟"
  );
});

Deno.test("tripPurposeLine empty city", () => {
  assertEquals(tripPurposeLine("leisure", ""), null);
});

Deno.test("tripPurposeLine whitespace around city", () => {
  assertEquals(
    tripPurposeLine("leisure", "  Alexandria  "),
    "أهلاً بيك في Alexandria. لو جاي فسحة، أقترح لك أماكن أكل وخروج؟"
  );
});

Deno.test("tripPurposeLine home", () => {
  assertEquals(tripPurposeLine("home", "Cairo"), null);
});

Deno.test("tripPurposeLine unknown", () => {
  assertEquals(tripPurposeLine("unknown", "Cairo"), null);
});
