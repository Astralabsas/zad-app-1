import { assertEquals } from "jsr:@std/assert";
import { findSameEvent, normalizeTitle, type OpenEvent } from "./lifeEventMatch.ts";

const DAY = 86_400_000;
const NOW = Date.parse("2026-12-22T12:00:00Z");
const ago = (d: number) => new Date(NOW - d * DAY).toISOString();
const at = (d: number) => new Date(NOW + d * DAY).toISOString();
const open = (o: Partial<OpenEvent>): OpenEvent =>
  ({ id: "e1", kind: "appointment", title: "موعد الدكتور", place: null, event_at: null, created_at: ago(2), ...o });
const next = (o: Partial<{ kind: string; title: string; event_at: string | null }> = {}) =>
  ({ kind: "appointment", title: "موعد الدكتور", place: null, event_at: null, ...o });

Deno.test("normalizeTitle strips marks, unifies letters, keeps words", () => {
  assertEquals(normalizeTitle("موعِد  الدكتورة أحمد!!"), "موعد الدكتوره احمد");
  assertEquals(normalizeTitle("طلب رقم ١٢٣"), "طلب رقم 123");
});
Deno.test("same title and kind within 2 days matches", () => {
  assertEquals(findSameEvent(next(), [open({})], NOW), "e1");
});
Deno.test("different kind never matches", () => {
  assertEquals(findSameEvent(next({ kind: "government" }), [open({})], NOW), null);
});
Deno.test("open window is 7 days inclusive", () => {
  assertEquals(findSameEvent(next(), [open({ created_at: ago(8) })], NOW), null);
  assertEquals(findSameEvent(next(), [open({ created_at: ago(7) })], NOW), "e1");
});
Deno.test("appointments more than 3 days apart are different", () => {
  assertEquals(findSameEvent(next({ event_at: at(4) }), [open({ event_at: at(0) })], NOW), null);
  assertEquals(findSameEvent(next({ event_at: at(3) }), [open({ event_at: at(0) })], NOW), "e1");
});
Deno.test("shipments ignore the date gap", () => {
  const o = open({ kind: "shipment", title: "شحنة امازون", event_at: at(0) });
  assertEquals(findSameEvent(next({ kind: "shipment", title: "شحنة امازون", event_at: at(10) }), [o], NOW), "e1");
});
Deno.test("containment needs 4 chars", () => {
  const o = open({ kind: "shipment", title: "شحنة امازون" });
  assertEquals(findSameEvent(next({ kind: "shipment", title: "شحنة امازون خرجت للتوصيل" }), [o], NOW), "e1");
  assertEquals(findSameEvent(next({ title: "abc def" }), [open({ title: "abc" })], NOW), null);
});
Deno.test("token overlap needs 0.6", () => {
  assertEquals(findSameEvent(next({ title: "a b c d e" }), [open({ title: "a b c d f" })], NOW), "e1");
  assertEquals(findSameEvent(next({ title: "a b c" }), [open({ title: "a b d" })], NOW), null);
});
Deno.test("several matches pick the latest", () => {
  const rows = [open({ id: "old", created_at: ago(3) }), open({ id: "new", created_at: ago(1) })];
  assertEquals(findSameEvent(next(), rows, NOW), "new");
});
Deno.test("empty normalized title never matches", () => {
  assertEquals(findSameEvent(next({ title: "!!" }), [open({ title: "!!" })], NOW), null);
});
