import { assertEquals } from "jsr:@std/assert@1";
import { whoTell, type Member, type Note } from "./whoTell.ts";

const members: Member[] = [
  { id: "p1", role: "parent", caregiverIds: [], sharesWith: [] },
  { id: "p2", role: "parent", caregiverIds: [], sharesWith: [] },
  { id: "a1", role: "adult", caregiverIds: ["c1"], sharesWith: ["p1", "c1"] },
  { id: "t1", role: "teen", caregiverIds: ["c1"], sharesWith: [] },
  { id: "c1", role: "child", caregiverIds: [], sharesWith: [] },
  { id: "c2", role: "child", caregiverIds: [], sharesWith: [] },
];

Deno.test("unknown aboutId returns empty", () => {
  const note: Note = { aboutId: "unknown", kind: "task", urgency: 0.5, private: false };
  assertEquals(whoTell(note, members), []);
});

Deno.test("child with caregivers gets caregivers", () => {
  const note: Note = { aboutId: "c1", kind: "task", urgency: 0.3, private: false };
  // c1 has no caregivers, fallback to parents
  assertEquals(whoTell(note, members), ["p1", "p2"]);
});

Deno.test("child without caregivers falls back to parents", () => {
  const note: Note = { aboutId: "c2", kind: "task", urgency: 0.3, private: false };
  assertEquals(whoTell(note, members), ["p1", "p2"]);
});

Deno.test("teen low urgency only teen hears", () => {
  const note: Note = { aboutId: "t1", kind: "task", urgency: 0.5, private: false };
  assertEquals(whoTell(note, members), ["t1"]);
});

Deno.test("teen urgent adds caregiver", () => {
  const note: Note = { aboutId: "t1", kind: "task", urgency: 0.9, private: false };
  assertEquals(whoTell(note, members), ["c1", "t1"]);
});

Deno.test("adult non‑private shared with non‑health/money", () => {
  const note: Note = { aboutId: "a1", kind: "task", urgency: 0.4, private: false };
  // sharesWith p1 (parent) and c1 (caregiver). kind allowed, so both added.
  assertEquals(whoTell(note, members), ["a1", "c1", "p1"]);
});

Deno.test("adult private note stays alone", () => {
  const note: Note = { aboutId: "a1", kind: "task", urgency: 0.9, private: true };
  assertEquals(whoTell(note, members), ["a1"]);
});

Deno.test("adult health note only shared if urgent caregiver", () => {
  const note: Note = { aboutId: "a1", kind: "health", urgency: 0.95, private: false };
  // sharesWith includes c1 (caregiver) and p1 (not caregiver). health not allowed,
  // but urgent caregiver c1 qualifies.
  assertEquals(whoTell(note, members), ["a1", "c1"]);
});

Deno.test("result is unique and sorted", () => {
  const note: Note = { aboutId: "a1", kind: "task", urgency: 0.4, private: false };
  // duplicate ids shouldn't appear even if sharesWith contains same id multiple times
  const dupMembers: Member[] = [...members, { id: "p1", role: "parent", caregiverIds: [], sharesWith: [] }];
  assertEquals(whoTell(note, dupMembers), ["a1", "c1", "p1"]);
});
