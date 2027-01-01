import { assert, assertEquals } from "jsr:@std/assert@1";
import { medicineHistory } from "./medicineHistory.ts";

Deno.test("history lists what left the pharmacy, with the reason", async () => {
  const rows = [{ name: "مضاد", stopped_at: "2026-05-01T10:00:00Z", stop_reason: "course_ended", row_data: {} }];
  let owner = "";
  const q = { select: () => q, eq: (_c: string, v: string) => (owner = v, q), order: () => q, limit: () => Promise.resolve({ data: rows, error: null }) };
  const sb = { from: () => q } as unknown as Parameters<typeof medicineHistory>[0];
  const out = JSON.parse(await medicineHistory(sb, "u1", {}));
  assertEquals(owner, "u1");
  assertEquals(out[0].stopped_on, "2026-05-01");
  assert(out[0].reason.includes("خلص"));
});
