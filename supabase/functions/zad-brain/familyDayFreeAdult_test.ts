// م١.٥: ميعادين للمنادي في نفس الوقت ⇒ الخطة تقترح كبير فاضي ياخد التاني، ومش قاصر.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { MeshMember, ProtectedLifeBlock } from "../_shared/familyAgentMesh.ts";
import type { FamilyOrTask } from "../_shared/familyOrOptimizer.ts";
import { freeAdultLines } from "./familyDayTool.ts";

const ME = "me", MOM = "mom", KID = "kid";
const mem = (userId: string, alias: string, over: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: userId, alias, role: "member", chatId: null, familyId: "fam", ...over });
const home = { sender: mem(ME, "أنا"), members: [mem(ME, "أنا"), mem(KID, "عمر", { memberKind: "child", childMode: true }), mem(MOM, "ماما")] };
const appt = (id: string, title: string, startMin: number, endMin: number, who = ME): FamilyOrTask => ({
  id: "appt:" + id, title, ownerUserId: ME, subjectName: "", startMin, endMin, priorityTier: "routine_outing",
  reschedulable: true, estimatedCost: 0, participantUserIds: [who],
});
const none = new Map<string, ProtectedLifeBlock[]>();

Deno.test("two of my appointments overlap: the free adult takes the later one, never the child", () => {
  const lines = freeAdultLines([appt("a", "الدكتور", 600, 660), appt("b", "مشوار المدرسة", 630, 690)], ME, home, none);
  assertEquals(lines.length, 1);
  assertStringIncludes(lines[0], "«مشوار المدرسة» ممكن يروحه ماما");
});

Deno.test("the only other adult is busy then: no suggestion", () => {
  const busy = new Map<string, ProtectedLifeBlock[]>([[MOM, [{ startMin: 600, endMin: 700, reason: "rest" }]]]);
  assertEquals(freeAdultLines([appt("a", "الدكتور", 600, 660), appt("b", "مشوار المدرسة", 630, 690)], ME, home, busy), []);
});

Deno.test("touching appointments are not a clash", () => {
  assertEquals(freeAdultLines([appt("a", "الدكتور", 600, 660), appt("b", "مشوار المدرسة", 660, 720)], ME, home, none), []);
});

Deno.test("a clash with someone else's appointment is not mine to hand over", () => {
  assertEquals(freeAdultLines([appt("a", "الدكتور", 600, 660), appt("b", "مشوار المدرسة", 630, 690, MOM)], ME, home, none), []);
});
