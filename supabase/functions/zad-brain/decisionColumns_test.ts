import { assertEquals } from "jsr:@std/assert@1";
import { decisionColumns } from "./decisionColumns.ts";

Deno.test("decisionColumns: empty and invalid give nothing", () => {
  assertEquals(decisionColumns({}), {});
  assertEquals(decisionColumns({ reasons: [" "], confidence: 2, alternatives: "x" }), {});
});
Deno.test("decisionColumns: valid values pass", () => {
  assertEquals(decisionColumns({ reasons: ["a"], confidence: 0.5, alternatives: ["b"] }), { reasons: ["a"], confidence: 0.5, alternatives: ["b"] });
});
