import { assert, assertEquals } from "jsr:@std/assert@1";
import { ERRAND_ASK, ERRAND_SOMEONE } from "../_shared/errandWhy.ts";
import { forcedIntentTool, forcedReply } from "./forcedIntent.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";

Deno.test("an imperative fetch with an amount is an errand, a past purchase is not", () => {
  for (const t of ["هات لبن ب 120 جنيه", "جيب عيش بـ٥٠ جنيه", "اشتري رز ب 30"]) assert(ERRAND_SOMEONE.test(t) && ERRAND_ASK.test(t), t);
  for (const t of ["اشتري لعبة ب 300 من كارت ماما", "اشتريت لبن ب 120 جنيه", "صرفت 120 على لبن", "هات الحساب"]) assertEquals(ERRAND_SOMEONE.test(t), false, t);
});

Deno.test("priced fetch request forces remind_member and hides log_transaction", () => {
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  const m = "هات لبن ب 120 جنيه";
  const hints = intentToolHints(m);
  assert(hints.includes("remind_member"));
  assertEquals(forcedIntentTool(m, hints), "remind_member");
  const names = scopeToolsForSpecialist(CHAT_TOOLS, "general", null, hints, m).map((t) => t.name);
  assertEquals(names.includes("log_transaction"), false);
});

Deno.test("forced errand reply carries the money-holder approval note", () => {
  const r = "scheduled: طلب «هات لبن ب 120» اتبعت لـعمر، وهيرد بنعم أو لأ. المبلغ 120 جنيه (فوق الحد): الصرف مستني موافقة صاحب فلوس البيت قبل ما يتدفع.";
  assert(forcedReply("remind_member", r).includes("مستني موافقة صاحب فلوس البيت"));
  assertEquals(forcedReply("remind_member", "scheduled: x"), "تمام، بعت الطلب لأهل البيت.");
});

Deno.test("plan_occasion needs no person and is offered for «جهز للعيد»", () => {
  const t = CHAT_TOOLS.find((x) => x.name === "plan_occasion")!;
  assertEquals((t.input_schema as { required: string[] }).required, []);
  for (const m of ["جهزلنا للعيد", "نجهز للعيد", "رتب لرمضان", "جهز للمدارس"]) assert(intentToolHints(m).includes("plan_occasion"), m);
});

Deno.test("system prompt explains family_facts only when the snapshot carries them", async () => {
  const { buildChatSystemPrompt } = await import("./index.ts");
  const withF = buildChatSystemPrompt({ memory: [], family_facts: ["ماما: بتحب الشاي"] });
  assert(withF.includes("family_facts") && withF.includes("مين قالها"));
  assertEquals(buildChatSystemPrompt({ memory: [] }).includes("family_facts"), false);
});

Deno.test("«افتكر إن…» answered «تمام، اتعملت.» with nothing written is an unbacked claim (live QA 21/12)", async () => {
  const { unbackedWriteClaim } = await import("./specialists.ts");
  assert(unbackedWriteClaim("افتكر إن اسم قطتي السري ZQP1", "تمام، اتعملت."));
  assertEquals(unbackedWriteClaim("افتكر إن اسم قطتي السري ZQP1", "عندي ملاحظة قديمة شبهها. أنهي الصح؟"), false);
});

Deno.test("remember: only a real save counts as a write; «افتكر إن…» is forced to remember", async () => {
  const { rememberSaved } = await import("../_shared/rememberOutcome.ts");
  const { forcedIntentTool } = await import("./forcedIntent.ts");
  assertEquals(rememberSaved("remember", "اتحفظت"), true);
  assertEquals(rememberSaved("remember", "سجّلت الجديدة، والقديمة بقت تاريخ"), true);
  assertEquals(rememberSaved("remember", "ماحفظتهاش: حساسة."), false);
  assertEquals(rememberSaved("remember", "فشل الحفظ: x"), false);
  assertEquals(rememberSaved("remember", "متعارضة مع ملاحظة متخزنة — ماخزنتش حاجة."), false);
  assertEquals(rememberSaved("add_shopping_item", "اتحفظت"), false);
  assertEquals(forcedIntentTool("افتكر إن اسم قطتي السري ZQP1", []), "remember");
  assertEquals(forcedIntentTool("احفظ إن قسط المدرسة أول الشهر", []), "remember");
  assertEquals(forcedIntentTool("افتكر إن اسم القطة إيه؟", []), null);
  assertEquals(forcedIntentTool("انت فاكر اسم قطتي", []), null);
});

Deno.test("occasion kind from the customer's words when the model drops kind", async () => {
  const { occasionKindFrom } = await import("./occasionOps.ts");
  assertEquals(occasionKindFrom("جهّزلنا خطة العيد (عيد الفطر) ووزّع المهام"), "eid");
  assertEquals(occasionKindFrom("اعمل خطة مناسبة العيد للبيت بميزانية 3000"), "eid");
  assertEquals(occasionKindFrom("نستعد لرمضان"), "ramadan");
  assertEquals(occasionKindFrom("جهز لدخول المدارس"), "school_start");
  assertEquals(occasionKindFrom("أجيب إيه لعيد ميلاد أحمد؟"), undefined);
  assertEquals(occasionKindFrom("البيت بعيد عن الشغل"), undefined);
  assertEquals(occasionKindFrom("ماما"), undefined);
});

Deno.test("money note is read from a remind_member result", async () => {
  const { moneyNoteIn } = await import("./forcedIntent.ts");
  const r = "scheduled: طلب «لبن» اتبعت لـQA-Dad. المبلغ 120 جنيه (فوق الحد): الصرف مستني موافقة صاحب فلوس البيت قبل ما يتدفع.";
  assertEquals(moneyNoteIn(r), "المبلغ 120 جنيه (فوق الحد): الصرف مستني موافقة صاحب فلوس البيت قبل ما يتدفع.");
  assertEquals(moneyNoteIn("scheduled: طلب «لبن» اتبعت"), undefined);
});

Deno.test("«جهّز خطة العيد» is forced to plan_occasion; a birthday or a question is not", () => {
  assertEquals(forcedIntentTool("جهّزلنا خطة العيد (عيد الفطر) ووزّع المهام على اللي مسؤول عن كل حاجة في البيت", []), "plan_occasion");
  assertEquals(forcedIntentTool("اعمل خطة مناسبة العيد للبيت بميزانية 3000 جنيه وابعت كل مهمة لصاحبها", []), "plan_occasion");
  assertEquals(forcedIntentTool("جهز عيد ميلاد أحمد", []), null);
  assertEquals(forcedIntentTool("العيد امتى؟", []), null);
});
