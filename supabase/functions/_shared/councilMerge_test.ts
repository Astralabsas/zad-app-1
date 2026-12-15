import { assertEquals } from "jsr:@std/assert@1";
import { councilMerge, Wish } from "./councilMerge.ts";

Deno.test("empty options returns null", () => {
  const result = councilMerge([], [], {});
  assertEquals(result, null);
});

Deno.test("veto removes an option", () => {
  const options = ["movie", "boardgames"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "movie", score: 1, veto: true },
    { memberId: "alice", option: "boardgames", score: 0.5, veto: false },
    { memberId: "bob", option: "movie", score: 0.9, veto: false },
    { memberId: "bob", option: "boardgames", score: 0.6, veto: false },
  ];
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "boardgames",
    total: 1.1,
    unhappy: [],
  });
});

Deno.test("all vetoed returns null", () => {
  const options = ["movie", "boardgames"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "movie", score: 0.8, veto: true },
    { memberId: "bob", option: "boardgames", score: 0.9, veto: true },
  ];
  const result = councilMerge(options, wishes, {});
  assertEquals(result, null);
});

Deno.test("weights affect total and negative weight treated as 0", () => {
  const options = ["hiking"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "hiking", score: 0.5, veto: false },
    { memberId: "bob", option: "hiking", score: 0.5, veto: false },
    { memberId: "carol", option: "hiking", score: 0.5, veto: false },
  ];
  const weights = { alice: 2, bob: -1 }; // carol defaults to 1
  const result = councilMerge(options, wishes, weights);
  assertEquals(result, {
    option: "hiking",
    total: 1.5, // 2*0.5 + 0*0.5 + 1*0.5 = 1.5
    unhappy: [],
  });
});

Deno.test("fairness beats slight total edge", () => {
  const options = ["park", "museum"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "park", score: 0.6, veto: false },
    { memberId: "bob", option: "park", score: 0.45, veto: false },
    { memberId: "alice", option: "museum", score: 0.5, veto: false },
    { memberId: "bob", option: "museum", score: 0.5, veto: false },
  ];
  // park total: 1.05, minScore: 0.45
  // museum total: 1.00, minScore: 0.50
  // totals within 0.1 (diff = 0.05), museum has higher minScore
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "museum",
    total: 1,
    unhappy: [],
  });
});

Deno.test("big total wins over fairness", () => {
  const options = ["park", "museum"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "park", score: 1.0, veto: false },
    { memberId: "bob", option: "park", score: 0.3, veto: false },
    { memberId: "alice", option: "museum", score: 0.55, veto: false },
    { memberId: "bob", option: "museum", score: 0.55, veto: false },
  ];
  // park total: 1.3, minScore: 0.3
  // museum total: 1.1, minScore: 0.55
  // totals difference is 0.2 > 0.1, museum not within 0.1 of best total
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "park",
    total: 1.3,
    unhappy: [],
  });
});

Deno.test("unknown option ignored", () => {
  const options = ["beach"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "space", score: 1, veto: true },
    { memberId: "alice", option: "beach", score: 0.8, veto: false },
  ];
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "beach",
    total: 0.8,
    unhappy: [],
  });
});

Deno.test("clamp scores outside [-1, 1]", () => {
  const options = ["dinner"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "dinner", score: 4.5, veto: false },
    { memberId: "bob", option: "dinner", score: -3.2, veto: false },
  ];
  // clamped: alice = 1, bob = -1 -> total = 0
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "dinner",
    total: 0,
    unhappy: ["bob"],
  });
});

Deno.test("unhappy list contains members with score < 0 sorted asc", () => {
  const options = ["camping"];
  const wishes: Wish[] = [
    { memberId: "charlie", option: "camping", score: -0.3, veto: false },
    { memberId: "alice", option: "camping", score: -0.7, veto: false },
    { memberId: "bob", option: "camping", score: 0.8, veto: false },
    { memberId: "dave", option: "camping", score: 0, veto: false },
  ];
  const result = councilMerge(options, wishes, {});
  assertEquals(result, {
    option: "camping",
    total: -0.2,
    unhappy: ["alice", "charlie"],
  });
});

Deno.test("missing wish counts as 0 for fairness min score", () => {
  const options = ["A", "B"];
  const wishes: Wish[] = [
    { memberId: "alice", option: "A", score: 0.25, veto: false },
    { memberId: "bob", option: "A", score: 0.25, veto: false },
    { memberId: "alice", option: "B", score: 0.45, veto: false },
    // bob sent no wish for B => score counts as 0
  ];
  // A total: 0.50, minScore: min(0.25, 0.25) = 0.25
  // B total: 0.45, minScore: min(0.45, 0) = 0
  // diff = 0.05 <= 0.1, A has higher minScore (0.25 > 0)
  const result = councilMerge(options, wishes, {});
  assertEquals(result?.option, "A");
});
