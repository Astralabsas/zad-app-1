import { assert, assertEquals } from "jsr:@std/assert@1";
import { identifyPrompt, parseIdentified, parsePrescription, prescriptionEmpty, prescriptionPrompt } from "./medicineScan.ts";

Deno.test("prompts forbid guessing, alternatives and doses", () => {
  for (const p of [identifyPrompt("EG"), prescriptionPrompt("EG")]) {
    assert(/NEVER guess/.test(p));
    assert(/alternative, a dose/.test(p));
  }
  assert(/patient's name/.test(prescriptionPrompt(null)));
});

Deno.test("identify keeps printed fields, nulls the rest, drops nameless", () => {
  const m = parseIdentified('```{"name":" Panadol  Extra ","strength":"500 mg","form":"","indication":"null"}```');
  assertEquals(m, { name: "Panadol Extra", strength: "500 mg", form: null, active_ingredient: null, indication: null });
  assertEquals(parseIdentified('{"name":""}'), null);
  assertEquals(parseIdentified('{"name":"null"}'), null);
  assertEquals(parseIdentified('Here it is: {"name":"Concor","strength":"5 mg"} {ignored}'), {
    name: "Concor", strength: "5 mg", form: null, active_ingredient: null, indication: null,
  });
  assertEquals(parseIdentified("not json"), null);
});

Deno.test("prescription flags illegible lines instead of guessing", () => {
  const lines = parsePrescription(JSON.stringify({ lines: [
    { drug: "Augmentin", strength: "1 g", quantity: 2, legible: true },
    { drug: "Aug???", strength: "x", quantity: "y", legible: false },
    { drug: "", legible: true },
    { drug: "Concor", strength: "5 mg", quantity: "1 box", legible: "false" },
  ] }))!;
  assertEquals(lines.length, 4);
  assertEquals(lines[0], { drug: "Augmentin", strength: "1 g", quantity: "2", legible: true });
  assertEquals(lines[1], { drug: null, strength: null, quantity: null, legible: false });
  assertEquals(lines[2].legible, false);
  assertEquals(lines[3], { drug: null, strength: null, quantity: null, legible: false });
  assertEquals(prescriptionEmpty(lines), false);
  assertEquals(prescriptionEmpty([lines[1]]), true);
  assertEquals(prescriptionEmpty(null), true);
});
