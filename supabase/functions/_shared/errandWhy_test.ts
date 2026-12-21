import { assert, assertEquals } from "jsr:@std/assert@1";
import { pickRunner, type RunnerCandidate } from "./errandWhy.ts";

Deno.test("all filtered -> null", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidates: RunnerCandidate[] = [
    {
      userId: "sender",
      alias: "Sender",
      isMinor: false,
      openErrands: 0,
    },
    {
      userId: "minor",
      alias: "Minor",
      isMinor: true,
      openErrands: 0,
    },
    {
      userId: "away",
      alias: "Away",
      isMinor: false,
      awayUntilIso: "2025-05-10T12:00:00Z",
      openErrands: 0,
    },
  ];

  const result = pickRunner(candidates, "sender", now);
  assertEquals(result, null);
});

Deno.test("away until in past is valid", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidates: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Alice",
      isMinor: false,
      awayUntilIso: "2025-05-10T09:00:00Z",
      openErrands: 1,
    },
  ];

  const result = pickRunner(candidates, "sender", now);
  assert(result !== null);
  assertEquals(result.userId, "u1");
});

Deno.test("rule 2: passes near shop within 6h picked (earliest first)", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidates: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Bob",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T14:30:00Z",
      openErrands: 5,
    },
    {
      userId: "u2",
      alias: "Alice",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T12:15:00Z",
      openErrands: 1,
    },
  ];

  const result = pickRunner(candidates, "sender", now);
  assert(result !== null);
  assertEquals(result.userId, "u2");
  assertEquals(result.why, "«Alice معدّي جنب المحل الساعة 12:15، فمش مشوار زيادة»");
});

Deno.test("passes-near outside 6h ignored", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidates: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Bob",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T17:00:00Z",
      openErrands: 3,
    },
    {
      userId: "u2",
      alias: "Alice",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T09:30:00Z",
      openErrands: 1,
    },
  ];

  const result = pickRunner(candidates, "sender", now);
  assert(result !== null);
  assertEquals(result.userId, "u2");
  assertEquals(result.why, "«Alice عنده أقل طلبات مفتوحة (1)»");
});

Deno.test("rule 3: fewest openErrands", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidates: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Bob",
      isMinor: false,
      openErrands: 4,
    },
    {
      userId: "u2",
      alias: "Alice",
      isMinor: false,
      openErrands: 2,
    },
  ];

  const result = pickRunner(candidates, "sender", now);
  assert(result !== null);
  assertEquals(result.userId, "u2");
  assertEquals(result.why, "«Alice عنده أقل طلبات مفتوحة (2)»");
});

Deno.test("ties: preserve input order", () => {
  const now = "2025-05-10T10:00:00Z";
  const candPassTie: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Bob",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T12:00:00Z",
      openErrands: 2,
    },
    {
      userId: "u2",
      alias: "Alice",
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T12:00:00Z",
      openErrands: 1,
    },
  ];

  const resultPass = pickRunner(candPassTie, "sender", now);
  assert(resultPass !== null);
  assertEquals(resultPass.userId, "u1");

  const candErrandTie: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: "Bob",
      isMinor: false,
      openErrands: 2,
    },
    {
      userId: "u2",
      alias: "Alice",
      isMinor: false,
      openErrands: 2,
    },
  ];

  const resultErrand = pickRunner(candErrandTie, "sender", now);
  assert(resultErrand !== null);
  assertEquals(resultErrand.userId, "u1");
});

Deno.test("null alias uses 'فرد من العيلة'", () => {
  const now = "2025-05-10T10:00:00Z";
  const candidatesPass: RunnerCandidate[] = [
    {
      userId: "u1",
      alias: null,
      isMinor: false,
      passesNearShopAtIso: "2025-05-10T11:05:00Z",
      openErrands: 1,
    },
  ];

  const resultPass = pickRunner(candidatesPass, "sender", now);
  assert(resultPass !== null);
  assertEquals(resultPass.why, "«فرد من العيلة معدّي جنب المحل الساعة 11:05، فمش مشوار زيادة»");

  const candidatesErrand: RunnerCandidate[] = [
    {
      userId: "u2",
      alias: null,
      isMinor: false,
      openErrands: 0,
    },
  ];

  const resultErrand = pickRunner(candidatesErrand, "sender", now);
  assert(resultErrand !== null);
  assertEquals(resultErrand.why, "«فرد من العيلة عنده أقل طلبات مفتوحة (0)»");
});
