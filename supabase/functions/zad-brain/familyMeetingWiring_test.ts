import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { familyMeetingEnabled, meetingBody, shouldRunMeeting } from "./familyMeetingWiring.ts";
import { familyMeeting } from "../_shared/familyMeeting.ts";

const on = (k: string) => (k === "ZAD_FAMILY_MEETING" ? "1" : undefined);
const off = () => undefined;
const FRI = new Date("2026-12-18T05:10:00Z");
const SAT = new Date("2026-12-19T05:10:00Z");

Deno.test("meeting runs only on Friday with the flag on", () => {
  assertEquals(shouldRunMeeting(on, FRI), true);
  assertEquals(shouldRunMeeting(on, SAT), false);
  assertEquals(shouldRunMeeting(off, FRI), false);
  assertEquals(familyMeetingEnabled(() => "off"), false);
});

Deno.test("body has headline, late and next-week lines", () => {
  const c = familyMeeting([
    { title: "الغسيل", owner: "أحمد", due: "2026-12-10", doneAt: null },
    { title: "المطبخ", owner: "سارة", due: "2026-12-20", doneAt: null },
  ], "2026-12-18");
  const b = meetingBody(c);
  assertStringIncludes(b, "متأخرة: الغسيل");
  assertStringIncludes(b, "سارة (١)".replace("١", "1"));
});

Deno.test("body names who carried the house only when more than one did", () => {
  const chore = (owner: string) => ({ title: "مهمة", owner, due: null, doneAt: "2026-12-16T10:00:00Z" });
  assertStringIncludes(
    meetingBody(familyMeeting([chore("سارة"), chore("سارة"), chore("أحمد")], "2026-12-18")),
    "شالوا البيت الأسبوع ده: سارة (2)، أحمد (1)",
  );
  assertEquals(meetingBody(familyMeeting([chore("سارة")], "2026-12-18")).includes("شالوا"), false);
});
