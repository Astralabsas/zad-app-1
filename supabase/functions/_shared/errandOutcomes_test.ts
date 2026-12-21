import { assertEquals } from "jsr:@std/assert@1";
import { errandOutcomes } from "./errandOutcomes.ts";

Deno.test("errandOutcomes: basic counts and median", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    // Handoff 1: accepted at 10:00, done at 10:10 (10 min)
    { handoff_id: "h1", to_status: "offered", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "accepted", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "done", at: "2024-01-09T10:10:00.000Z" },
    // Handoff 2: accepted at 11:00, done at 11:30 (30 min)
    { handoff_id: "h2", to_status: "offered", at: "2024-01-09T11:00:00.000Z" },
    { handoff_id: "h2", to_status: "accepted", at: "2024-01-09T11:00:00.000Z" },
    { handoff_id: "h2", to_status: "done", at: "2024-01-09T11:30:00.000Z" },
    // Handoff 3: declined
    { handoff_id: "h3", to_status: "offered", at: "2024-01-09T12:00:00.000Z" },
    { handoff_id: "h3", to_status: "declined", at: "2024-01-09T12:05:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
    h2: "runner1",
    h3: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  assertEquals(result["runner1"], {
    offered: 3,
    accepted: 2,
    done: 2,
    declined: 1,
    unavailable: 0,
    medianMinutesToDone: 20,
  });
});

Deno.test("errandOutcomes: ignores rows older than 30 days", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    // This is 31 days ago
    { handoff_id: "h1", to_status: "offered", at: "2023-12-10T00:00:00.000Z" },
    { handoff_id: "h1", to_status: "accepted", at: "2023-12-10T00:00:00.000Z" },
    { handoff_id: "h1", to_status: "done", at: "2023-12-10T00:10:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  assertEquals(result["runner1"], undefined);
});

Deno.test("errandOutcomes: handles unordered rows", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    // Done comes before accepted in array, but accepted is earlier in time
    { handoff_id: "h1", to_status: "done", at: "2024-01-09T10:10:00.000Z" },
    { handoff_id: "h1", to_status: "accepted", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "offered", at: "2024-01-09T09:50:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  assertEquals(result["runner1"], {
    offered: 1,
    accepted: 1,
    done: 1,
    declined: 0,
    unavailable: 0,
    medianMinutesToDone: 10,
  });
});

Deno.test("errandOutcomes: excludes done before accepted from median", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    // Accepted at 10:00, but done at 09:00 (before accepted)
    { handoff_id: "h1", to_status: "offered", at: "2024-01-09T09:00:00.000Z" },
    { handoff_id: "h1", to_status: "done", at: "2024-01-09T09:00:00.000Z" },
    { handoff_id: "h1", to_status: "accepted", at: "2024-01-09T10:00:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  assertEquals(result["runner1"], {
    offered: 1,
    accepted: 1,
    done: 1,
    declined: 0,
    unavailable: 0,
    medianMinutesToDone: null,
  });
});

Deno.test("errandOutcomes: even count median is mean of two middles", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    // Handoff 1: 10 min
    { handoff_id: "h1", to_status: "accepted", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "done", at: "2024-01-09T10:10:00.000Z" },
    // Handoff 2: 20 min
    { handoff_id: "h2", to_status: "accepted", at: "2024-01-09T11:00:00.000Z" },
    { handoff_id: "h2", to_status: "done", at: "2024-01-09T11:20:00.000Z" },
    // Handoff 3: 30 min
    { handoff_id: "h3", to_status: "accepted", at: "2024-01-09T12:00:00.000Z" },
    { handoff_id: "h3", to_status: "done", at: "2024-01-09T12:30:00.000Z" },
    // Handoff 4: 40 min
    { handoff_id: "h4", to_status: "accepted", at: "2024-01-09T13:00:00.000Z" },
    { handoff_id: "h4", to_status: "done", at: "2024-01-09T13:40:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
    h2: "runner1",
    h3: "runner1",
    h4: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  // Durations: 10, 20, 30, 40. Median = (20 + 30) / 2 = 25
  assertEquals(result["runner1"], {
    offered: 4,
    accepted: 4,
    done: 4,
    declined: 0,
    unavailable: 0,
    medianMinutesToDone: 25,
  });
});

Deno.test("errandOutcomes: ignores unknown handoffs", () => {
  const nowIso = "2024-01-10T00:00:00.000Z";
  const rows = [
    { handoff_id: "h1", to_status: "offered", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "accepted", at: "2024-01-09T10:00:00.000Z" },
    { handoff_id: "h1", to_status: "done", at: "2024-01-09T10:10:00.000Z" },
    // h2 is not in runnerOf
    { handoff_id: "h2", to_status: "offered", at: "2024-01-09T11:00:00.000Z" },
    { handoff_id: "h2", to_status: "accepted", at: "2024-01-09T11:00:00.000Z" },
    { handoff_id: "h2", to_status: "done", at: "2024-01-09T11:20:00.000Z" },
  ];
  const runnerOf = {
    h1: "runner1",
  };

  const result = errandOutcomes(rows, runnerOf, nowIso);

  assertEquals(result["runner1"], {
    offered: 1,
    accepted: 1,
    done: 1,
    declined: 0,
    unavailable: 0,
    medianMinutesToDone: 10,
  });
});

Deno.test("errandOutcomes: handoff missing from runnerOf is ignored", () => {
  const rows = [{
    handoff_id: "x",
    to_status: "done",
    at: "2024-01-09T00:00:00.000Z",
  }];
  assertEquals(errandOutcomes(rows, {}, "2024-01-10T00:00:00.000Z"), {});
});
