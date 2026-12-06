// الدوا: العقل مايوصفش ومايقترحش بديل ولا جرعة، في البرومبت الكامل وبرومبت Groq المختصر (طلب المالك ٢٠٢٦-١٢-٠٦).
import { assert } from "jsr:@std/assert@1";
import { buildChatSystemPrompt } from "./index.ts";
import { buildGroqSystemPrompt } from "./groqPrompt.ts";

Deno.test("the full prompt refuses to prescribe and names only registered medicines", () => {
  const p = buildChatSystemPrompt({ customer: {} });
  assert(/ماتوصفش حاجة/.test(p));
  assert(/قرار \*\*الدكتور أو الصيدلي\*\*/.test(p));
  assert(/ممنوع منعاً باتاً تذكر أو تقترح/.test(p));
});

Deno.test("the Groq prompt refuses to prescribe too", () => {
  const p = buildGroqSystemPrompt({}, "", "");
  assert(/ماتوصفش.*الدكتور أو الصيدلي/.test(p));
  assert(/ممنوع تذكر أو تقترح أي دوا/.test(p));
});
