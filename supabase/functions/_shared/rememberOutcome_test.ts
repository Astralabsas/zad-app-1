import { assertEquals } from "jsr:@std/assert@1";
import { CONFLICT_REPLY, rememberOutcome } from "./rememberOutcome.ts";

Deno.test("conflict case: starts with متعارضة", () => {
  assertEquals(
    rememberOutcome("متعارضة مع ملاحظة متخزنة — ماخزنتش حاجة. اسأل العميل"),
    "conflict",
  );
});

Deno.test("refused case: starts with مرفوض", () => {
  assertEquals(
    rememberOutcome("مرفوض: الملاحظة المستنية دي مش موجودة."),
    "refused",
  );
});

Deno.test("pending case: contains keywords", () => {
  assertEquals(rememberOutcome("ركنتها لحد ما العميل يأكد"), "pending");
});

Deno.test("saved case: non-empty and no special keywords", () => {
  assertEquals(rememberOutcome("اتحفظت: اسم القطة"), "saved");
});

Deno.test("invalid inputs: empty, undefined, or objects", () => {
  assertEquals(rememberOutcome(""), "refused");
  assertEquals(rememberOutcome(undefined), "refused");
  assertEquals(rememberOutcome({}), "refused");
});

Deno.test("CONFLICT_REPLY ends with Arabic question mark", () => {
  assertEquals(CONFLICT_REPLY.endsWith("؟"), true);
});
