// بند ٥: نص نسخة البيت المربوط مابيقولش مين نايم ولا يطلب تأكيد.
import { assert, assertStringIncludes } from "jsr:@std/assert@1";
import { relayNote } from "./voiceMoments.ts";

Deno.test("the linked home's note names nobody of the other home", () => {
  const linked = relayNote({ text: "x" }, { relayed_from: "u", linked: "l" }).text;
  assertStringIncludes(linked, "بيتكم مربوط");
  assert(!linked.includes("نايم"));
  assertStringIncludes(relayNote({ text: "x" }, { relayed_from: "u", relayed_from_name: "ماما" }).text, "ماما نايم");
});
