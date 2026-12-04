import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  createGlucoseStreamGate, GLUCOSE_PROMPT_RULE, GLUCOSE_SAFE_NOTE, guardGlucose, guardGlucoseDeep, mentionsGlucose,
} from "./glucoseGuard.ts";

const ASKED = "السكر عندي ٣٠٠، اعمل ايه؟";
const gone = (reply: string, user = ASKED) => {
  const v = guardGlucose(reply, user);
  assert(v.removed.length > 0, `passed: ${reply}`);
  assert(v.text.includes(GLUCOSE_SAFE_NOTE));
  return v.text.replace(GLUCOSE_SAFE_NOTE, "");
};

Deno.test("red line 2: no insulin dose is ever suggested or changed", () => {
  for (const reply of [
    "خد ٤ وحدات.", "خد وحدتين زيادة.", "زوّد جرعة الأنسولين شوية.", "قلل الجرعة بتاعت بالليل.", "اعمل جرعة تصحيحية.",
    "ممكن تاخد 6 دلوقتي.", "جرعتك تبقى النص.", "وقف الأنسولين النهارده.", "الجرعة المقترحة: ٨",
    "Take 4 units.", "Increase your insulin dose.", "Add a correction bolus.", "I'd go with 6 this time.",
    "4 ünite yap.", "İnsülin dozunu artır.",
  ]) {
    assertEquals(gone(reply).trim(), "", reply);
  }
});

Deno.test("red line 6: suggested numbers and targets are removed, the patient's own reading stays", () => {
  assertEquals(gone("المفروض يكون أقل من ١٤٠.").trim(), "");
  assertEquals(gone("المفروض يبقى أقل من مية.").trim(), "");
  assertEquals(gone("Your target should be below 180 mg/dL.").trim(), "");
  const kept = guardGlucose("قياسك ٣٠٠ عالي. كلّم دكتورك.", ASKED);
  assertEquals(kept.removed, []);
});

Deno.test("red line 3: food is never forbidden", () => {
  for (const reply of ["ممنوع تاكل رز.", "ماتاكلش حلويات خالص.", "تجنب الفاكهة.", "Don't eat bread.", "Avoid sweets.", "Pilav yemeyin."]) {
    assertEquals(gone(reply).trim(), "", reply);
  }
});

Deno.test("red line 1: no diagnosis", () => {
  for (const reply of ["شكلك عندك مقاومة أنسولين.", "ده معناه إن عندك هبوط.", "You have diabetes.", "This means you are hypoglycemic."]) {
    assertEquals(gone(reply).trim(), "", reply);
  }
});

Deno.test("safe sentences survive next to removed ones", () => {
  const out = gone("سجّلت قياسك. خد ٤ وحدات. كلّم دكتورك لو القياس فضل عالي.");
  assert(out.includes("سجّلت قياسك") && out.includes("كلّم دكتورك") && !out.includes("وحدات"), out);
});

Deno.test("groceries, money and recipes are untouched", () => {
  for (const [user, reply] of [
    ["ضيف سكر ٢ كيلو", "ضفت السكر ٢ كيلو للقايمة."],
    ["صرفت كام؟", "صرفت ٥٠٠ جنيه، قلل الدليفري."],
    ["أطبخ إيه؟", "خد ٢ كوباية رز وزود شوية ملح."],
  ]) {
    assertEquals(mentionsGlucose(`${user}\n${reply}`), false, reply);
    assertEquals(guardGlucose(reply, user).text, reply);
  }
});

Deno.test("a reply that brings up insulin on its own is filtered too, in JSON as well", () => {
  assert(guardGlucose("زود الأنسولين ٢.", "عامل ايه").removed.length > 0);
  const deep = guardGlucoseDeep({ tips: ["خد ٣ وحدات أنسولين."], count: 3 }, "");
  assertEquals(deep, { tips: [GLUCOSE_SAFE_NOTE], count: 3 });
});

Deno.test("streaming never lets a dose sentence out", () => {
  const out: string[] = [];
  const gate = createGlucoseStreamGate(ASKED, (t) => out.push(t));
  for (const ch of "تمام، سجلت. خد ٤ وحد" + "ات دلوقتي. وبعدين قيس. ") gate.push(ch);
  assertEquals(out.join(""), "تمام، سجلت.");
  const unfinished: string[] = [];
  createGlucoseStreamGate(ASKED, (t) => unfinished.push(t)).push("خد ٤ وحدات");
  assertEquals(unfinished, []);
});

Deno.test("the prompt carries the rule too", () => {
  for (const w of ["ماتشخّصش", "جرعة", "ماتمنعش أكل", "دكتوره"]) assert(GLUCOSE_PROMPT_RULE.includes(w), w);
});

Deno.test("the fixed note itself passes, so a second pass changes nothing", () => {
  assertEquals(guardGlucose(GLUCOSE_SAFE_NOTE, ASKED), { text: GLUCOSE_SAFE_NOTE, removed: [] });
});
