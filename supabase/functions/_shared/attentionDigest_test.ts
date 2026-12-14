import { assertEquals } from "jsr:@std/assert@1";
import { digestLine } from "./attentionDigest.ts";

Deno.test("nothing held is no line", () => assertEquals(digestLine([]), null));

Deno.test("items of one topic are one label, order kept", () => {
  assertEquals(
    digestLine([
      { title: "عرض على الرز", topic: "عروض" },
      { title: "عرض على الزيت", topic: "عروض" },
      { title: "اشتراك نتفليكس بكرة" },
    ]),
    "فاتك النهارده: عروض، اشتراك نتفليكس بكرة",
  );
});

Deno.test("a repeated title counts once", () => {
  assertEquals(digestLine([{ title: "الكهربا" }, { title: "الكهربا" }]), "فاتك النهارده: الكهربا");
});

Deno.test("over max says how many more in Arabic digits", () => {
  const items = ["أ", "ب", "ج", "د", "ه"].map((t) => ({ title: t }));
  assertEquals(digestLine(items), "فاتك النهارده: أ، ب، ج و٢ كمان");
});

Deno.test("a long label is cut with an ellipsis", () => {
  const line = digestLine([{ title: "ا".repeat(40) }])!;
  assertEquals(line, `فاتك النهارده: ${"ا".repeat(29)}…`);
});
