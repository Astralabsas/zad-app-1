import { assertEquals } from "jsr:@std/assert@1";
import {
  PersonalFact,
  shareOfferLine,
  shareSuggestions,
} from "./shareSuggest.ts";

const now = new Date("2024-01-01T12:00:00Z").getTime();
const sixtyDaysAgo = new Date(now - 60 * 24 * 60 * 60 * 1000).toISOString();
const sixtyOneDaysAgo = new Date(now - 61 * 24 * 60 * 60 * 1000).toISOString();

const baseFact: PersonalFact = {
  id: "1",
  note: "test",
  evidence_count: 3,
  last_seen: new Date(now).toISOString(),
  shared: false,
};

Deno.test("shareSuggestions filters", () => {
  const isSensitive = (n: string) => n.includes("secret");

  const facts: PersonalFact[] = [
    { ...baseFact, id: "ok", note: "I like tea" },
    { ...baseFact, id: "shared", shared: true },
    { ...baseFact, id: "declined", declined_share: true },
    { ...baseFact, id: "sensitive", note: "my secret" },
    { ...baseFact, id: "low_evidence", evidence_count: 2 },
    { ...baseFact, id: "old", last_seen: sixtyOneDaysAgo },
    { ...baseFact, id: "boundary", last_seen: sixtyDaysAgo },
  ];

  const results = shareSuggestions(facts, isSensitive, now);
  assertEquals(results.length, 2);
  assertEquals(results[0].id, "ok");
  assertEquals(results[1].id, "boundary");
});

Deno.test("shareSuggestions sorting", () => {
  const facts: PersonalFact[] = [
    {
      ...baseFact,
      id: "low_count",
      evidence_count: 3,
      last_seen: new Date(now).toISOString(),
    },
    {
      ...baseFact,
      id: "high_count",
      evidence_count: 10,
      last_seen: sixtyDaysAgo,
    },
    {
      ...baseFact,
      id: "recent",
      evidence_count: 10,
      last_seen: new Date(now).toISOString(),
    },
  ];

  const results = shareSuggestions(facts, () => false, now, 3);
  assertEquals(results[0].id, "recent"); // highest count, most recent
  assertEquals(results[1].id, "high_count"); // highest count, older
  assertEquals(results[2].id, "low_count"); // lower count
});

Deno.test("shareSuggestions max limit", () => {
  const facts: PersonalFact[] = [
    { ...baseFact, id: "1" },
    { ...baseFact, id: "2" },
    { ...baseFact, id: "3" },
  ];
  const results = shareSuggestions(facts, () => false, now, 2);
  assertEquals(results.length, 2);
});

Deno.test("shareOfferLine format", () => {
  const fact: PersonalFact = {
    ...baseFact,
    note: "أحب القهوة",
    evidence_count: 5,
  };
  const line = shareOfferLine(fact);
  assertEquals(line, "أشارك العيلة إن أحب القهوة؟ (قلتها 5 مرات)");
});
