import { assertEquals } from "jsr:@std/assert@1";
import { choreLoad } from "./choreLoad.ts";

const members = [
  { id: "m1", user_id: "u1", alias: "أحمد" },
  { id: "m2", user_id: "u2", alias: "سارة" },
  { id: "m3", user_id: null, alias: " " },
];
const chore = (assigned_to: string | null, completed_by: string | null, is_completed: boolean, minutes: number | null = null) =>
  ({ assigned_to, completed_by, is_completed, minutes });

Deno.test("the one who did the chore gets the credit, not its owner", () => {
  assertEquals(choreLoad(members, [chore("m1", "u2", true, 30), chore("m1", null, true), chore("m1", null, false, 20)], "u1"), [
    { name: "سارة", done_week: 1, done_minutes: 30, open: 0, open_minutes: 0 },
    { name: "أحمد", me: true, done_week: 1, done_minutes: 15, open: 1, open_minutes: 20 },
    { name: "فرد", done_week: 0, done_minutes: 0, open: 0, open_minutes: 0 },
  ]);
});

Deno.test("a doer who left the family falls back to the owner", () => {
  assertEquals(choreLoad(members, [chore("m2", "gone", true)], "u1")[0].name, "سارة");
});

Deno.test("no balance for one person, no chores, or chores of nobody here", () => {
  assertEquals(choreLoad(members.slice(0, 1), [chore("m1", null, false)], "u1"), []);
  assertEquals(choreLoad(members, [], "u1"), []);
  assertEquals(choreLoad(members, [chore(null, null, false)], "u1"), []);
});
