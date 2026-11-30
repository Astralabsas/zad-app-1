import { assertEquals } from "jsr:@std/assert@1";
import { areaTrendsKey, makeReadCache } from "./readCache.ts";

Deno.test("read cache: hit inside the ttl, miss after it", () => {
  const c = makeReadCache<string>(1000);
  c.set("k", "v", 0);
  assertEquals(c.get("k", 999), "v");
  assertEquals(c.get("k", 1000), undefined);
  assertEquals(c.size(), 0);
});

Deno.test("read cache: evicts the oldest past the cap", () => {
  const c = makeReadCache<number>(1000, 2);
  c.set("a", 1, 0);
  c.set("b", 2, 0);
  c.set("c", 3, 0);
  assertEquals(c.get("a", 1), undefined);
  assertEquals(c.get("c", 1), 3);
});

Deno.test("area trends key never shares across users or windows", () => {
  assertEquals(areaTrendsKey("u1", 14) === areaTrendsKey("u2", 14), false);
  assertEquals(areaTrendsKey("u1", 14) === areaTrendsKey("u1", 30), false);
});
