import { assertEquals } from "jsr:@std/assert@1";
import { routedTools } from "./intentRouterWiring.ts";

Deno.test("router: intents become tools, flag-off tool dropped", async () => {
  Deno.env.set("ZAD_BUY_TALK", "1"); Deno.env.delete("ZAD_PRIORITY_PLAN");
  const got = await routedTools("x", () => Promise.resolve('["buy","clash","web"]'), true);
  Deno.env.delete("ZAD_BUY_TALK");
  assertEquals(got.includes("web_search"), true);
  assertEquals(got.includes("priority_plan"), false);
});
Deno.test("router: timeout and error fall back to []", async () => {
  assertEquals(await routedTools("x", () => new Promise(() => {}), true), []);
  assertEquals(await routedTools("x", () => Promise.reject(new Error("boom")), true), []);
});
Deno.test("router: flag off makes no call", async () => {
  assertEquals(await routedTools("x", () => { throw new Error("called"); }, false), []);
});
