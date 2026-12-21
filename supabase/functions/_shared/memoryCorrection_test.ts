import { assertEquals } from "jsr:@std/assert@1";
import { parseMemoryCorrection } from "./memoryCorrection.ts";

Deno.test("parse forget", () => {
  assertEquals(parseMemoryCorrection("انسى إن أنا بحب السمك"), {
    action: "forget",
    about: "أنا بحب السمك",
  });
  assertEquals(parseMemoryCorrection("امسح اني بروح الجيم"), {
    action: "forget",
    about: "اني بروح الجيم",
  });
});

Deno.test("parse correct", () => {
  assertEquals(
    parseMemoryCorrection("مش صح إن أنا بحب السمك، الصح إني بحب اللحمة"),
    {
      action: "correct",
      about: "أنا بحب السمك",
      now: "إني بحب اللحمة",
    }
  );
});

Deno.test("parse correct fallback", () => {
  assertEquals(parseMemoryCorrection("مش صح إن أنا بحب السمك"), {
    action: "forget",
    about: "أنا بحب السمك",
  });
});

Deno.test("parse share", () => {
  assertEquals(parseMemoryCorrection("شارك مع العيلة إن أنا بحب السمك"), {
    action: "share",
    about: "أنا بحب السمك",
  });
  assertEquals(parseMemoryCorrection("شارك إن أنا بحب السمك مع البيت"), {
    action: "share",
    about: "أنا بحب السمك",
  });
});

Deno.test("parse private", () => {
  assertEquals(parseMemoryCorrection("خلي أنا بحب السمك ليا بس"), {
    action: "private",
    about: "أنا بحب السمك",
  });
  assertEquals(parseMemoryCorrection("خلّي إن أنا بحب السمك سر"), {
    action: "private",
    about: "أنا بحب السمك",
  });
});

Deno.test("parse empty about", () => {
  assertEquals(parseMemoryCorrection("انسى إن"), null);
  assertEquals(parseMemoryCorrection("مش صح إن ، الصح "), null);
});

Deno.test("parse unrelated text", () => {
  assertEquals(parseMemoryCorrection("اشتري لبن"), null);
});

Deno.test("strip trailing punctuation", () => {
  assertEquals(parseMemoryCorrection("انسى إن أنا بحب السمك؟"), {
    action: "forget",
    about: "أنا بحب السمك",
  });
  assertEquals(parseMemoryCorrection("انسى إن أنا بحب السمك..."), {
    action: "forget",
    about: "أنا بحب السمك",
  });
});
