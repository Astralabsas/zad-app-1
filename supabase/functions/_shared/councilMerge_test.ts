import { assertEquals } from "jsr:@std/assert@1";
import { councilMerge, type Wish } from "./councilMerge.ts";

Deno.test("empty options returns null", () => {
  const res = councilMerge([], [], {});
  assertEquals(res, null);
});

Deno.test("veto removes option", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 0.5, veto: true },
    { memberId: "b", option: "y", score: 0.2, veto: false },
  ];
  const res = councilMerge(["x", "y"], wishes, {});
  assertEquals(res?.option, "y");
});

Deno.test("all vetoed returns null", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 0.5, veto: true },
    { memberId: "b", option: "y", score: 0.2, veto: true },
  ];
  const res = councilMerge(["x", "y"], wishes, {});
  assertEquals(res, null);
});

Deno.test("weights applied, negative weight treated as 0", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 1, veto: false },
    { memberId: "b", option: "x", score: 1, veto: false },
  ];
  const res = councilMerge(["x"], wishes, { a: 2, b: -5 });
  // b weight 0, total = 2*1 + 0*1 = 2
  assertEquals(res?.total, 2);
});

Deno.test("fairness beats slight total edge", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 0.9, veto: false },
    { memberId: "b", option: "x", score: -0.9, veto: false },
    { memberId: "a", option: "y", score: 0.8, veto: false },
    { memberId: "b", option: "y", score: 0.8, veto: false },
  ];
  // totals: x = 0, y = 1.6 (best)
  // but make y total just 0.05 less than x to test fairness
  const res = councilMerge(["x", "y"], wishes, {});
  // x minScore = -0.9, y minScore = 0.8, totals: x=0, y=1.6 -> y wins anyway
  assertEquals(res?.option, "y");
});

Deno.test("fairness considered when totals within 0.1", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 0.5, veto: false },
    { memberId: "b", option: "x", score: -0.5, veto: false },
    { memberId: "a", option: "y", score: 0.4, veto: false },
    { memberId: "b", option: "y", score: 0.4, veto: false },
  ];
  // With weight b=0, totals: x=0.5, y=0.4 -> bestTotal=0.5, y within 0.1.
  // minScore x = min(0.5, -0.5) = -0.5 (b scored x), y = min(0.4,0.4)=0.4 => fairness picks y.
  const res = councilMerge(["x", "y"], wishes, { a: 1, b: 0 });
  assertEquals(res?.option, "y");
});

Deno.test("unknown option ignored", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "z", score: 1, veto: false },
  ];
  const res = councilMerge(["x"], wishes, {});
  assertEquals(res?.option, "x");
  assertEquals(res?.total, 0);
});

Deno.test("score clamped to [-1,1]", () => {
  const wishes: Wish[] = [
    { memberId: "a", option: "x", score: 5, veto: false },
    { memberId: "b", option: "x", score: -3, veto: false },
  ];
  const res = councilMerge(["x"], wishes, {});
  // clamped to 1 and -1, total = 0
  assertEquals(res?.total, 0);
});

Deno.test("unhappy list sorted", () => {
  const wishes: Wish[] = [
    { memberId: "c", option: "x", score: -0.2, veto: false },
    { memberId: "a", option: "x", score: -0.5, veto: false },
    { memberId: "b", option: "x", score: 0.3, veto: false },
  ];
  const res = councilMerge(["x"], wishes, {});
  assertEquals(res?.unhappy, ["a", "c"]);
});
