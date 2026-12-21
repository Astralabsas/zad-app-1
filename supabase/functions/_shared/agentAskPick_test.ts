import { assertEquals } from "jsr:@std/assert@1";
import { pickAgentAsk, type OpenAsk } from "./agentAskPick.ts";

Deno.test("empty open list returns null", () => {
  assertEquals(pickAgentAsk([], "hello world"), null);
});

Deno.test("single ask returns its id", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "what is up", created_at: "2023-01-01T00:00:00Z" },
  ];
  assertEquals(pickAgentAsk(open, "anything"), "1");
});

Deno.test("alias picks among two askers", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "question one", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "bob", question: "question two", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text contains "alice", so only alice's ask is a candidate
  assertEquals(pickAgentAsk(open, "hey alice what is up"), "1");
});

Deno.test("word overlap picks correct ask", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "how are you doing today", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "bob", question: "what is the weather like", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text shares "how", "are", "you", "doing", "today" with ask 1 (5 words)
  // Text shares "what", "is", "the", "weather", "like" with ask 2 (5 words)
  // Wait, let's make it distinct.
  const open2: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "how are you doing today", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "bob", question: "what is the weather like", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text: "how are you" -> overlaps with ask 1 (3 words: how, are, you)
  // Ask 2 overlap: 0
  assertEquals(pickAgentAsk(open2, "how are you"), "1");
});

Deno.test("tie with same alias picks newest", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "hello world", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "alice", question: "goodbye world", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text: "world" -> overlaps with both (1 word each)
  // Tie, same alias -> newest is id 2
  assertEquals(pickAgentAsk(open, "world"), "2");
});

Deno.test("tie with different aliases returns null", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "alice", question: "hello world", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "bob", question: "goodbye world", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text: "world" -> overlaps with both (1 word each)
  // Tie, different aliases -> null
  assertEquals(pickAgentAsk(open, "world"), null);
});

Deno.test("1-letter alias is ignored for filtering", () => {
  const open: OpenAsk[] = [
    { id: "1", fromAlias: "a", question: "question one", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", fromAlias: "b", question: "question two", created_at: "2023-01-02T00:00:00Z" },
  ];
  // Text contains "a" but alias length < 2, so no filtering by alias.
  // Candidates = all.
  // Text: "question one" -> overlaps with ask 1 (2 words: question, one)
  // Ask 2 overlap: 1 word (question)
  // Pick ask 1
  assertEquals(pickAgentAsk(open, "question one"), "1");
});
