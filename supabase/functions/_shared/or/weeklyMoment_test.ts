import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { type WeeklyMomentInput, pickWeeklyMoment } from "./weeklyMoment.ts";

const base = (o: Partial<WeeklyMomentInput> = {}): WeeklyMomentInput => ({
  today: "2026-06-15",
  enabled: true,
  lastSentOn: null,
  lastKind: null,
  lastThankedMemberId: null,
  thanks: [],
  members: [],
  outings: [],
  available: null,
  photos: [],
  ...o,
});
const kid = { memberId: "a", age: 8, needsCalm: false, dislikes: [] as string[] };
const park = { id: "park", cost: 100, minAge: 3, needsCalm: false };

Deno.test("disabled returns null", () => {
  assertEquals(pickWeeklyMoment(base({ enabled: false, thanks: [{ memberId: "a", doneCount: 5 }] })), null);
});

Deno.test("6 days blocks, exactly 7 days allows", () => {
  const thanks = [{ memberId: "a", doneCount: 5 }];
  assertEquals(pickWeeklyMoment(base({ thanks, lastSentOn: "2026-06-09" })), null);
  assertEquals(pickWeeklyMoment(base({ thanks, lastSentOn: "2026-06-08" })), { kind: "thanks", memberId: "a", doneCount: 5 });
  assertEquals(pickWeeklyMoment(base({ thanks, lastSentOn: "2026-06-20" })), null);
});

Deno.test("thanks needs 3 and skips last week's person", () => {
  assertEquals(pickWeeklyMoment(base({ thanks: [{ memberId: "a", doneCount: 2 }] })), null);
  assertEquals(
    pickWeeklyMoment(base({ thanks: [{ memberId: "b", doneCount: 4 }, { memberId: "a", doneCount: 4 }] })),
    { kind: "thanks", memberId: "a", doneCount: 4 },
  );
  assertEquals(
    pickWeeklyMoment(base({
      lastThankedMemberId: "a",
      thanks: [{ memberId: "a", doneCount: 9 }, { memberId: "b", doneCount: 3 }],
    })),
    { kind: "thanks", memberId: "b", doneCount: 3 },
  );
});

Deno.test("outing budget: above 10% refused, exactly 10% accepted", () => {
  const o = { members: [kid], outings: [park] };
  assertEquals(pickWeeklyMoment(base({ ...o, available: 999 })), null);
  assertEquals(pickWeeklyMoment(base({ ...o, available: 1000 })), { kind: "outing", outingId: "park", cost: 100 });
  assertEquals(pickWeeklyMoment(base({ ...o, available: null })), null);
  assertEquals(pickWeeklyMoment(base({ ...o, available: Infinity })), null);
});

Deno.test("null age blocks outing with minAge 3", () => {
  assertEquals(pickWeeklyMoment(base({ members: [kid, { ...kid, memberId: "b", age: null }], outings: [park], available: 5000 })), null);
});

Deno.test("calm rule", () => {
  const calmKid = { ...kid, needsCalm: true };
  assertEquals(pickWeeklyMoment(base({ members: [calmKid], outings: [park], available: 5000 })), null);
  const calm = { ...park, id: "library", cost: 50, needsCalm: true };
  assertEquals(pickWeeklyMoment(base({ members: [calmKid], outings: [park, calm], available: 5000 })), { kind: "outing", outingId: "library", cost: 50 });
});

Deno.test("dislikes block an outing, cheapest wins, ties by id", () => {
  const zoo = { ...park, id: "zoo", cost: 80 };
  const farm = { ...park, id: "farm", cost: 80 };
  assertEquals(pickWeeklyMoment(base({ members: [{ ...kid, dislikes: ["zoo"] }], outings: [zoo, park], available: 5000 })), { kind: "outing", outingId: "park", cost: 100 });
  assertEquals(pickWeeklyMoment(base({ members: [kid], outings: [zoo, farm, park], available: 5000 })), { kind: "outing", outingId: "farm", cost: 80 });
});

Deno.test("memory picks the oldest with the right yearsAgo", () => {
  const photos = [
    { id: "p2", takenOn: "2024-06-15" },
    { id: "p1", takenOn: "2021-06-15" },
    { id: "p3", takenOn: "2021-06-16" },
    { id: "p4", takenOn: "2026-06-15" },
  ];
  assertEquals(pickWeeklyMoment(base({ photos })), { kind: "memory", photoId: "p1", yearsAgo: 5 });
});

Deno.test("29 February photo matches 28 February in 2027 only", () => {
  const photos = [{ id: "leap", takenOn: "2024-02-29" }];
  assertEquals(pickWeeklyMoment(base({ today: "2027-02-28", photos })), { kind: "memory", photoId: "leap", yearsAgo: 3 });
  assertEquals(pickWeeklyMoment(base({ today: "2028-02-28", photos })), null);
  assertEquals(pickWeeklyMoment(base({ today: "2028-02-29", photos })), { kind: "memory", photoId: "leap", yearsAgo: 4 });
});

Deno.test("lastKind rotation and single-candidate exception", () => {
  const photos = [{ id: "p", takenOn: "2020-06-15" }];
  const thanks = [{ memberId: "a", doneCount: 5 }];
  assertEquals(pickWeeklyMoment(base({ photos, thanks })), { kind: "memory", photoId: "p", yearsAgo: 6 });
  assertEquals(pickWeeklyMoment(base({ photos, thanks, lastKind: "memory" })), { kind: "thanks", memberId: "a", doneCount: 5 });
  assertEquals(pickWeeklyMoment(base({ photos, lastKind: "memory" })), { kind: "memory", photoId: "p", yearsAgo: 6 });
  assertEquals(pickWeeklyMoment(base({ photos, thanks, members: [kid], outings: [park], available: 5000, lastKind: "thanks" })), { kind: "memory", photoId: "p", yearsAgo: 6 });
});

Deno.test("invalid dates throw RangeError", () => {
  assertThrows(() => pickWeeklyMoment(base({ today: "2026-02-30" })), RangeError);
  assertThrows(() => pickWeeklyMoment(base({ lastSentOn: "2026-13-01" })), RangeError);
  assertThrows(() => pickWeeklyMoment(base({ photos: [{ id: "x", takenOn: "nope" }] })), RangeError);
});

Deno.test("input is not mutated", () => {
  const input = base({
    thanks: [{ memberId: "b", doneCount: 4 }, { memberId: "a", doneCount: 4 }],
    members: [kid],
    outings: [park],
    available: 5000,
    photos: [{ id: "p", takenOn: "2020-06-15" }],
  });
  const copy = structuredClone(input);
  pickWeeklyMoment(input);
  assertEquals(input, copy);
});
