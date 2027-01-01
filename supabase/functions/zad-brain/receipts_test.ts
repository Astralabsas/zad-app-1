import { assert, assertEquals } from "jsr:@std/assert@1";
import { customerLine, historyForAnswer, isToolFailure, isWrite, forModel, MODEL_ONLY, silentWriteFallback, visibleReceipts } from "./receipts.ts";
import { identityOverwrites } from "../_shared/customerProfile.ts";

Deno.test("receipts: a read tool never becomes a receipt (web_search JSON used to reach Telegram)", () => {
  const hits = JSON.stringify("1. سعر الرز\nhttps://x.test\n...");
  assertEquals(isWrite("web_search", hits, false), false);
  assertEquals(isWrite("find_nearby_stores", "مفيش موقع محفوظ للعميل — قوله يفعّل …", false), false);
});

Deno.test("receipts: a write is a receipt; a failure is not, whatever its prefix", () => {
  assertEquals(isWrite("add_inventory_item", "اتضاف للمخزون", true), true);
  assertEquals(isWrite("add_shopping_item", "اتضافت لقائمة التسوق", false), true);
  assertEquals(isWrite("add_shopping_item", "فشل الإضافة: timeout", false), false);
  assertEquals(isToolFailure("مرفوض: الوقت مش مفهوم"), true);
  assertEquals(isToolFailure("تم — بدأ تحدي"), false);
});

Deno.test("receipts: the profile write stays out of what the customer sees", () => {
  const executed = [
    { tool: "update_customer_profile", ok: true, summary: "status=saved fields=preferred_name" },
    { tool: "add_inventory_item", ok: true, summary: "اتضاف للمخزون" },
  ];
  assertEquals(visibleReceipts(executed).map((e) => e.tool), ["add_inventory_item"]);
});

Deno.test("receipts: a silent write with no model text still answers, never an empty turn", () => {
  const silent = [{ tool: "update_customer_profile" }];
  assertEquals(silentWriteFallback("", silent, 0), "تمام");
  assertEquals(silentWriteFallback("أهلاً يا مو!", silent, 0), "أهلاً يا مو!");
  assertEquals(silentWriteFallback("", [{ tool: "add_inventory_item" }], 0), "");
  assertEquals(silentWriteFallback("", [], 0), "");
});

Deno.test("profile: a joke name cannot overwrite the real one without confirmation", () => {
  assertEquals(identityOverwrites({ preferred_name: "مو شريف" }, { preferred_name: "بيتر باركر" }), ["preferred_name"]);
  assertEquals(identityOverwrites({ preferred_name: null }, { preferred_name: "مو شريف" }), []);
  assertEquals(identityOverwrites(null, { preferred_name: "مو" }), []);
  assertEquals(identityOverwrites({ preferred_name: "Mo" }, { preferred_name: "mo " }), []);
  assertEquals(identityOverwrites({ preferred_name: "مو" }, { preferred_name: null }), []);
  assertEquals(identityOverwrites({ gender: "male" }, { gender: "female" }), ["gender"]);
  assertEquals(identityOverwrites({ gender: "male" }, { city: "جدة" }), []);
});

Deno.test("needsAnswerAfterTools: a search that came back to silence gets one more call, nothing else does", async () => {
  const { needsAnswerAfterTools } = await import("./receipts.ts");
  // «كم سعر الذهب اليوم» — web_search ran, the reply was empty (2026-10-01).
  assertEquals(needsAnswerAfterTools({ reply: "", toolAttempted: true, executed: 0, proposals: 0 }), true);
  assertEquals(needsAnswerAfterTools({ reply: "الجرام بـ٤٠٠٠", toolAttempted: true, executed: 0, proposals: 0 }), false);
  // A write has its receipt; a proposal has its card; no tool means the model chose silence.
  assertEquals(needsAnswerAfterTools({ reply: "", toolAttempted: true, executed: 1, proposals: 0 }), false);
  assertEquals(needsAnswerAfterTools({ reply: "", toolAttempted: true, executed: 0, proposals: 1 }), false);
  assertEquals(needsAnswerAfterTools({ reply: "", toolAttempted: false, executed: 0, proposals: 0 }), false);
});

Deno.test("the answer call sees the results as text, with no tool calls to repeat", () => {
  const flat = historyForAnswer([
    { role: "user", text: "مين كسب كاس العالم للأندية آخر مرة؟" },
    { role: "assistant", toolCalls: [{ id: "a", name: "web_search", input: { query: "كأس العالم للأندية" } }] },
    { role: "tool", results: [{ id: "a", name: "web_search", content: "مفيش نتايج من النت دلوقتي." }] },
    { role: "assistant", toolCalls: [{ id: "b", name: "web_search", input: { query: "club world cup winner" } }] },
    { role: "tool", results: [{ id: "b", name: "web_search", content: "1. Chelsea win the Club World Cup" }] },
  ]);
  // One user turn: the question, then both results inside their section.
  assertEquals(flat.length, 1);
  assertEquals(flat[0].role, "user");
  const text = (flat[0] as { text: string }).text;
  assert(text.startsWith("مين كسب"));
  assert(text.includes("=== نتايج الأدوات"));
  assert(text.includes("Chelsea"));
  assert(flat.every((t) => t.role !== "tool" && !("toolCalls" in t)));
});

Deno.test("earlier conversation keeps its turns, alternating", () => {
  const flat = historyForAnswer([
    { role: "user", text: "أهلاً" },
    { role: "assistant", text: "أهلاً بيك" },
    { role: "user", text: "سعر الدولار؟" },
    { role: "assistant", text: "ثواني أشوف", toolCalls: [{ id: "x", name: "web_search", input: {} }] },
    { role: "tool", results: [{ id: "x", name: "web_search", content: "٤٨٫٥" }] },
  ]);
  assertEquals(flat.map((t) => t.role), ["user", "assistant", "user", "assistant", "user"]);
});

Deno.test("recordCall: a write is a receipt, a read is consulted, a refusal is neither", async () => {
  const { recordCall } = await import("./receipts.ts");
  const executed: Array<{ tool: string; ok: boolean; summary: string }> = [];
  const consulted: string[] = [];
  assertEquals(recordCall(executed, consulted, "web_search", "1. FIFA Club World Cup …", false), false);
  assertEquals(recordCall(executed, consulted, "add_shopping_item", "اتضافت لقائمة التسوق", true), true);
  assertEquals(recordCall(executed, consulted, "add_inventory_item", "مرفوض: الصنف مش موجود", false), false);
  assertEquals(executed.map((e) => e.tool), ["add_shopping_item"]);
  assertEquals(consulted, ["web_search"]);
});

Deno.test("receipts: the customer never reads the status code or the notes written for the model", () => {
  const seen = visibleReceipts([{
    tool: "remind_member", ok: true,
    summary: "scheduled: طلب «لبن» اتبعت لـسارة، وهيرد بنعم أو لأ — ماتقولش إنه وافق. اختارته زاد بالعدل: طلباتها هي الأقل. قول للعميل السبب.",
  }])[0].summary;
  assertEquals(seen, "طلب «لبن» اتبعت لـسارة، وهيرد بنعم أو لأ. اختارته زاد بالعدل: طلباتها هي الأقل.");
  assertEquals(
    customerLine("scheduled: اتجدول لـبابا (خلال دقايق) — **لسه ماوصلش**، هيوصله لوحده. ماتقولش إنه وصل."),
    "اتجدول لـبابا (خلال دقايق) — لسه ماوصلش، هيوصله لوحده.",
  );
});

Deno.test("receipts: the customer's own words and a plain result stay as they are", () => {
  assertEquals(customerLine("طلب «قول للعميل يستنى. ماتقولش لحد» اتبعت"), "طلب «قول للعميل يستنى. ماتقولش لحد» اتبعت");
  assertEquals(customerLine("اتضاف للمخزون: رز 2.5 كيلو"), "اتضاف للمخزون: رز 2.5 كيلو");
  assertEquals(customerLine("اتسجل 50 ج.م. في البقالة"), "اتسجل 50 ج.م. في البقالة");
});

Deno.test("receipts: what memory recalled and what the model should ask never reach the customer", () => {
  const booked = "تم تسجيل الميعاد «جلسة علاج» الخميس، ٥:٠٠ م — هفكّرك بصوتي في وقته.";
  const recalled = `${MODEL_ONLY}فاكر عن الميعاد ده: «والدتي عندها ٧٥ سنة.\nالإيجار ٣٥٠٠»، «الغاز والنت أول الشهر» — قولها في جملة.`;
  const ask = `${MODEL_ONLY}اسأل العميل السؤال ده بس: «أفكّر ماما؟». لو وافق: «أفكّره» ⇒ remind_member.`;
  for (const extra of [recalled, ask, recalled + ask]) {
    assertEquals(visibleReceipts([{ tool: "add_appointment", summary: booked + extra }])[0].summary, booked);
  }
});

Deno.test("receipts: forModel notes are cut, and no notes add nothing", () => {
  assertEquals(forModel(" "), "");
  assertEquals(customerLine(`اتسجل "بنادول" في الصيدلية.${forModel("اسأله الساعة كام، وماتخترعش ميعاد.")}`), 'اتسجل "بنادول" في الصيدلية.');
});

Deno.test("a saved birthday, note or preference is a write though no counter moved", () => {
  assert(isWrite("remember_occasion", "اتحفظ عيد ميلاد يوسف يوم 12 مارس", false));
  assert(isWrite("set_item_preference", "اتسجّل: لبن مش المراعي.", false));
  assert(isWrite("remember", "اتحفظت", false));
  assertEquals(isWrite("remember_occasion", "فشل الحفظ: x", false), false);
  assertEquals(isWrite("remember", "متعارضة مع ملاحظة", false), false);
});
