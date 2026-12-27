import { assertEquals } from "jsr:@std/assert@1";
import { removable } from "./remove_qa_accounts.ts";

const NOW = Date.parse("2026-12-28T00:00:00Z");
const user = (id: string, email: string, created_at = "2026-12-26T17:23:35Z") => ({ id, email, created_at });
const qa = (id: string, at?: string) => user(id, `qa-dream-${id}-0a1b2c@zad-qa.invalid`, at);

Deno.test("only old throwaway accounts alone among their own go", () => {
  const users = [
    qa("karim"), qa("hala"), qa("new", "2026-12-27T12:00:00Z"), qa("mixed"), qa("unclaimed"),
    user("real", "someone@example.com"),
    user("near", "qa-dream-x-0a1b2c@zad-qa.invalid.example.com"),
    user("upper", "QA-dream-x-0a1b2c@zad-qa.invalid"),
  ];
  const members = [
    { family_id: "a", user_id: "karim" }, { family_id: "a", user_id: "hala" },
    { family_id: "b", user_id: "mixed" }, { family_id: "b", user_id: "real" },
    { family_id: "c", user_id: "unclaimed" }, { family_id: "c", user_id: null },
  ];
  assertEquals(removable(users, members, NOW), { ids: ["karim", "hala"], matching: 5, tooNew: 1, sharedFamily: 2 });
});
