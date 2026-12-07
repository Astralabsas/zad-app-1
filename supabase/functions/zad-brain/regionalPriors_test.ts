import { assert, assertEquals } from "jsr:@std/assert@1";
import { groqTail, loadRegionalPriorsBlock, PRIOR_N0, priorWeight, regionalPriorsBlock } from "./regionalPriors.ts";

const EG = [
  { kind: "staple", key: "عيش", data: {} },
  { kind: "meal", key: "محشي", data: { when: ["friday", "winter"] } },
];

Deno.test("a new home gets its country's priors, in two lines", () => {
  const block = regionalPriorsBlock(EG, 0);
  assert(block.includes("عيش"));
  assert(block.includes("محشي (الجمعة والشتا)"));
  assertEquals(block.split("\n").filter((l) => l.startsWith("- ")).length, 2);
});

Deno.test("the prior fades with the home's own data and then stops", () => {
  assertEquals(priorWeight(0), 1);
  assertEquals(priorWeight(PRIOR_N0), 0.5);
  assert(regionalPriorsBlock(EG, PRIOR_N0) !== "");
  assertEquals(regionalPriorsBlock(EG, PRIOR_N0 + 1), "");
});

Deno.test("no rows, no country or a failed read is silence", async () => {
  assertEquals(regionalPriorsBlock([], 0), "");
  const broken = {
    from: () => ({
      select: () => {
        throw new Error("down");
      },
    }),
  };
  assertEquals(await loadRegionalPriorsBlock(broken, ["u"], "EG"), "");
  assertEquals(await loadRegionalPriorsBlock(broken, ["u"], "غير معروف"), "");
});

Deno.test("the Groq fallback prompt carries the regional seed too", () => {
  const regional_priors = regionalPriorsBlock(EG, 0);
  const tail = groqTail({ purchase: "P", regional_priors, soul: "S" });
  assertEquals(tail, "P" + regional_priors);
});
