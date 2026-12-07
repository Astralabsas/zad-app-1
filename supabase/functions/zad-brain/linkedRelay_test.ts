// بند ٥: نص نسخة البيت المربوط مابيقولش مين نايم ولا يطلب تأكيد.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { linkedLockScreen, relayNote } from "./voiceMoments.ts";

Deno.test("the linked home's note names nobody of the other home", () => {
  const linked = relayNote({ text: "x" }, { relayed_from: "u", linked: "l" }).text;
  assertStringIncludes(linked, "بيتكم مربوط");
  assert(!linked.includes("نايم"));
  assertStringIncludes(relayNote({ text: "x" }, { relayed_from: "u", relayed_from_name: "ماما" }).text, "ماما نايم");
});

Deno.test("outside the app the linked home sees a name and nothing else", () => {
  for (const facts of [
    { child_name: "يوسف", starts_at: "2026-12-07T10:00:00Z" },
    { sender_name: "يوسف", message_id: "m" },
    { subject_name: "يوسف", medicine_name: "Concor" },
  ]) {
    const shown = linkedLockScreen(facts);
    assertEquals(shown.text, "في حاجة عاجلة تخص يوسف — افتح التطبيق للتفاصيل");
    assertEquals(shown.speech, shown.text);
    assert(!/Concor|طوارئ|ميعاد|جرعة|دوا/.test(`${shown.title} ${shown.text}`));
  }
  assertStringIncludes(linkedLockScreen({}).text, "تخص الطفل");
});
