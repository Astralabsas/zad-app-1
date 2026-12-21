import { assertEquals } from "jsr:@std/assert@1";
import { parsePermissionReply } from "./permissionReply.ts";

Deno.test("later phrases", () => {
  assertEquals(parsePermissionReply("بعدين"), "later");
  assertEquals(parsePermissionReply("مش دلوقتي"), "later");
  assertEquals(parsePermissionReply("مش دلوقت"), "later");
  assertEquals(parsePermissionReply("later"), "later");
  assertEquals(parsePermissionReply("ايوه بس بعدين"), "later");
});

Deno.test("deny words", () => {
  assertEquals(parsePermissionReply("لا"), "deny");
  assertEquals(parsePermissionReply("لأ"), "deny");
  assertEquals(parsePermissionReply("لاء"), "deny");
  assertEquals(parsePermissionReply("متردش"), "deny");
  assertEquals(parsePermissionReply("ماتردش"), "deny");
  assertEquals(parsePermissionReply("no"), "deny");
  assertEquals(parsePermissionReply("خاص"), "deny");
  assertEquals(parsePermissionReply("خليها ليا"), "deny");
  assertEquals(parsePermissionReply("لا ماشي"), "deny");
});

Deno.test("allow words", () => {
  assertEquals(parsePermissionReply("ايوه"), "allow");
  assertEquals(parsePermissionReply("اه"), "allow");
  assertEquals(parsePermissionReply("ماشي"), "allow");
  assertEquals(parsePermissionReply("تمام"), "allow");
  assertEquals(parsePermissionReply("رد"), "allow");
  assertEquals(parsePermissionReply("اكيد"), "allow");
  assertEquals(parsePermissionReply("yes"), "allow");
  assertEquals(parsePermissionReply("ok"), "allow");
  assertEquals(parsePermissionReply("موافق"), "allow");
});

Deno.test("unclear", () => {
  assertEquals(parsePermissionReply(""), "unclear");
  assertEquals(parsePermissionReply("   "), "unclear");
  assertEquals(parsePermissionReply("رددت"), "unclear");
  assertEquals(parsePermissionReply("hello"), "unclear");
});

Deno.test("normalization: diacritics and alef forms", () => {
  // "ايوه" with diacritics: اِيوَه -> should normalize to ايوه
  assertEquals(parsePermissionReply("اِيوَه"), "allow");
  // "لا" with diacritics: لاَ -> should normalize to لا
  assertEquals(parsePermissionReply("لاَ"), "deny");
  // Alef forms: أ -> ا
  assertEquals(parsePermissionReply("أيوه"), "allow");
  // إ -> ا
  assertEquals(parsePermissionReply("إيوه"), "allow");
  // آ -> ا
  assertEquals(parsePermissionReply("آيوه"), "allow");
  // ة -> ه
  assertEquals(parsePermissionReply("موافقه"), "allow");
});

Deno.test("punctuation stripping", () => {
  assertEquals(parsePermissionReply("ايوه."), "allow");
  assertEquals(parsePermissionReply("لا!"), "deny");
  assertEquals(parsePermissionReply("ماشي،"), "allow");
  assertEquals(parsePermissionReply("ok?"), "allow");
});

Deno.test("whole word vs substring for deny", () => {
  // "خاص" as whole word -> deny
  assertEquals(parsePermissionReply("خاص"), "deny");
  // "خاص" as part of another word should not trigger deny
  assertEquals(parsePermissionReply("خاصة"), "unclear");
});

Deno.test("whole word vs substring for allow", () => {
  // "رد" as whole word -> allow
  assertEquals(parsePermissionReply("رد"), "allow");
  // "رد" as part of another word should not trigger allow
  assertEquals(parsePermissionReply("رددت"), "unclear");
});
