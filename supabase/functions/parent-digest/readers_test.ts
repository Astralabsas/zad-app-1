import { assertEquals } from "jsr:@std/assert@1";
import { readsChildReport } from "./readers.ts";

Deno.test("a child's weekly report reaches parents, not every adult in the home", () => {
  const reads = (role: string, member_kind: string | null) => readsChildReport({ role, member_kind });
  assertEquals(reads("admin", null), true);
  assertEquals(reads("admin", "elder"), true);
  assertEquals(reads("member", "parent"), true);
  assertEquals(reads("member", "spouse"), true);
  assertEquals(reads("member", null), true);
  for (const kind of ["relative", "elder", "other", "child"]) assertEquals(reads("member", kind), false, kind);
  assertEquals(reads("child", null), false);
  assertEquals(reads("child", "parent"), false);
});
