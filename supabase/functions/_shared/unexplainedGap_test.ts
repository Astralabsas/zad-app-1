import { assertEquals } from "jsr:@std/assert@1";
import { unexplainedGap, Txn } from "./unexplainedGap.ts";

Deno.test("no txns, no change -> none", () => {
  const res = unexplainedGap(100, 100, [], "2023-01-01");
  assertEquals(res.direction, "none");
  assertEquals(res.question, null);
  assertEquals(res.gap, 0);
});

Deno.test("float precision 0.1+0.2 stays exact", () => {
  const txns: Txn[] = [{ amount: 0.1, at: "2023-01-02" }, { amount: 0.2, at: "2023-01-02" }];
  const res = unexplainedGap(0, 0.3, txns, "2023-01-01");
  assertEquals(res.direction, "none");
  assertEquals(res.gap, 0);
});

Deno.test("txns before since are ignored", () => {
  const txns: Txn[] = [{ amount: 50, at: "2022-12-31" }];
  const res = unexplainedGap(0, 0, txns, "2023-01-01");
  assertEquals(res.direction, "none");
  assertEquals(res.gap, 0);
});

Deno.test("within tolerance -> none", () => {
  const txns: Txn[] = [{ amount: 10, at: "2023-01-02" }];
  const res = unexplainedGap(0, 14, txns, "2023-01-01", 5);
  // expected = 10, now = 14, gap = 4 <= tolerance
  assertEquals(res.direction, "none");
  assertEquals(res.question, null);
});

Deno.test("more gap produces correct Arabic question", () => {
  const txns: Txn[] = [{ amount: 20, at: "2023-01-02" }];
  const res = unexplainedGap(0, 26, txns, "2023-01-01");
  // expected 20, now 26, gap 6 (> default tolerance 5)
  assertEquals(res.direction, "more");
  assertEquals(res.gap, 6);
  assertEquals(res.question, "فيه ٦ زيادة في الرصيد مش متسجلة، جت منين؟");
});

Deno.test("less gap produces correct Arabic question with decimals", () => {
  const txns: Txn[] = [{ amount: 30.75, at: "2023-01-02" }];
  const res = unexplainedGap(0, 20, txns, "2023-01-01");
  // expected 30.75, now 20, gap -10.75
  assertEquals(res.direction, "less");
  assertEquals(res.question, "فيه ١٠٫٧٥ ناقصة من الرصيد مش متسجلة، اتصرفت في إيه؟");
});

Deno.test("format whole vs fractional numbers", () => {
  // whole number
  const resWhole = unexplainedGap(0, 150, [], "2023-01-01");
  // gap = 150, direction more
  assertEquals(resWhole.question, "فيه ١٥٠ زيادة في الرصيد مش متسجلة، جت منين؟");
  // fractional with one decimal (should keep two decimals)
  const resFrac = unexplainedGap(0, 12.5, [], "2023-01-01");
  assertEquals(resFrac.question, "فيه ١٢٫٥٠ زيادة في الرصيد مش متسجلة، جت منين؟");
});

Deno.test("custom tolerance zero", () => {
  const txns: Txn[] = [{ amount: 10, at: "2023-01-02" }];
  const res = unexplainedGap(0, 10, txns, "2023-01-01", 0);
  assertEquals(res.direction, "none");
  const res2 = unexplainedGap(0, 10.04, txns, "2023-01-01", 0);
  assertEquals(res2.direction, "more");
});
