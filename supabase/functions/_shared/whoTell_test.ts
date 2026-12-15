import { assertEquals } from "jsr:@std/assert@1";
import { type Member, type Note, whoTell } from "./whoTell.ts";

const sampleMembers: Member[] = [
  { id: "parent_1", role: "parent", caregiverIds: [], sharesWith: ["parent_2"] },
  { id: "parent_2", role: "parent", caregiverIds: [], sharesWith: ["parent_1"] },
  { id: "adult_1", role: "adult", caregiverIds: ["parent_1"], sharesWith: ["parent_1", "adult_2"] },
  { id: "adult_2", role: "adult", caregiverIds: [], sharesWith: [] },
  { id: "teen_1", role: "teen", caregiverIds: ["parent_1", "parent_2"], sharesWith: [] },
  { id: "child_1", role: "child", caregiverIds: ["parent_1"], sharesWith: [] },
  { id: "child_orphan", role: "child", caregiverIds: ["non_existent"], sharesWith: [] },
];

Deno.test("unknown aboutId returns empty array", () => {
  const note: Note = { aboutId: "unknown_id", kind: "task", urgency: 0.5, private: false };
  assertEquals(whoTell(note, sampleMembers), []);
});

Deno.test("child to caregivers", () => {
  const note: Note = { aboutId: "child_1", kind: "health", urgency: 0.2, private: false };
  assertEquals(whoTell(note, sampleMembers), ["parent_1"]);
});

Deno.test("child without caregivers to parents", () => {
  const note: Note = { aboutId: "child_orphan", kind: "task", urgency: 0.1, private: true };
  assertEquals(whoTell(note, sampleMembers), ["parent_1", "parent_2"]);
});

Deno.test("teen low urgency alone", () => {
  const note: Note = { aboutId: "teen_1", kind: "task", urgency: 0.5, private: false };
  assertEquals(whoTell(note, sampleMembers), ["teen_1"]);
});

Deno.test("teen urgent adds caregiver", () => {
  const note: Note = { aboutId: "teen_1", kind: "task", urgency: 0.8, private: false };
  assertEquals(whoTell(note, sampleMembers), ["parent_1", "parent_2", "teen_1"]);
});

Deno.test("adult private stays alone", () => {
  const note: Note = { aboutId: "adult_1", kind: "task", urgency: 0.5, private: true };
  assertEquals(whoTell(note, sampleMembers), ["adult_1"]);
});

Deno.test("adult health shared only when urgent caregiver", () => {
  // Low urgency health: stays alone despite sharesWith
  const lowHealth: Note = { aboutId: "adult_1", kind: "health", urgency: 0.5, private: false };
  assertEquals(whoTell(lowHealth, sampleMembers), ["adult_1"]);

  // Urgent health: parent_1 is in caregiverIds and sharesWith => shared
  // adult_2 is in sharesWith but NOT in caregiverIds => not shared with adult_2
  const urgentHealth: Note = { aboutId: "adult_1", kind: "health", urgency: 0.95, private: false };
  assertEquals(whoTell(urgentHealth, sampleMembers), ["adult_1", "parent_1"]);
});

Deno.test("unique and sorted", () => {
  // Teen with schedule kind adds caregivers, verify order and uniqueness
  const membersWithDups: Member[] = [
    { id: "z_teen", role: "teen", caregiverIds: ["c_parent", "a_parent", "c_parent"], sharesWith: [] },
    { id: "c_parent", role: "parent", caregiverIds: [], sharesWith: [] },
    { id: "a_parent", role: "parent", caregiverIds: [], sharesWith: [] },
  ];
  const note: Note = { aboutId: "z_teen", kind: "schedule", urgency: 0.1, private: false };
  assertEquals(whoTell(note, membersWithDups), ["a_parent", "c_parent", "z_teen"]);
});
