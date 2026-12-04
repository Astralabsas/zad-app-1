import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildMenu } from "../zad-brain/menuTool.ts";
import { loadHouseholdTastes, NO_TASTES, statedFoodTaste, tastesPrompt } from "./householdTastes.ts";

const db = (answer: unknown) => ({ rpc: () => Promise.resolve(answer) }) as never;

Deno.test("reads the unnamed household list, and a failure is no tastes", async () => {
  assertEquals(await loadHouseholdTastes(db({ data: { likes: ["ملوخية"], dislikes: ["== سبانخ"] } }), "u"), {
    likes: ["ملوخية"],
    dislikes: ["سبانخ"],
  });
  assertEquals(await loadHouseholdTastes(db({ error: { message: "x" } }), "u"), NO_TASTES);
});

Deno.test("the prompt is a preference, never a ban, and empty without tastes", () => {
  assertEquals(tastesPrompt(NO_TASTES), "");
  const p = tastesPrompt({ likes: [], dislikes: ["سبانخ"] });
  assertStringIncludes(p, "تفضيل مش منع");
  assertStringIncludes(p, "سبانخ");
});

Deno.test("the chef and the menu read it", async () => {
  assertStringIncludes(await Deno.readTextFile(new URL("../zad-core-intelligence/index.ts", import.meta.url)), "tastesPrompt(await loadHouseholdTastes(");
  assertStringIncludes(await Deno.readTextFile(new URL("../zad-brain/execHouseholdLookups.ts", import.meta.url)), "loadHouseholdTastes(sb, userId)");
});

Deno.test("only plain talk about eating is recorded", () => {
  assertEquals(statedFoodTaste("انا مش باكل بامية خالص"), { item: "بامية", liked: false });
  assertEquals(statedFoodTaste("بحب أكل الملوخية"), { item: "الملوخية", liked: true });
  for (const m of ["بحب السفر", "مش باكل بعد ١٠", "عندي حساسية ومش باكل سوداني", "هو انا مش باكل سمك؟"]) {
    assertEquals(statedFoodTaste(m), null, m);
  }
});

Deno.test("a member's dislike lowers a dish, never removes it", async () => {
  const dishes = [{ name: "طاجن بامية", cost: 10, tags: [] }, { name: "رز", cost: 10, tags: [] }];
  const tastes = { likes: [], dislikes: ["بامية"] };
  const one = await buildMenu(dishes, new Map(), { days: 1, budget: 100 }, tastes);
  assertEquals(one.names.get(one.plan.days[0]!), "رز");
  const two = await buildMenu(dishes, new Map(), { days: 2, budget: 100 }, tastes);
  assertEquals(two.plan.days.length, 2);
  assertEquals([two.dropped, two.plan.feasible], [[], true]);
});
