import { assert, assertEquals } from "jsr:@std/assert@1";
import { mealImage } from "./mealImage.ts";

function deps(response: () => Response) {
  const cache = new Map<string, Record<string, unknown>>();
  return {
    cache,
    apiKey: "k",
    fetchFn: (() => Promise.resolve(response())) as typeof fetch,
    cacheGet: (k: string) => Promise.resolve(cache.get(k) ?? null),
    cacheSet: (k: string, _a: string, v: Record<string, unknown>) => Promise.resolve(void cache.set(k, v)),
  };
}

Deno.test("Pexels refusing (429, 401) still gives the recipe a picture, and nothing is cached", async () => {
  for (const status of [429, 401, 500]) {
    const d = deps(() => new Response("{}", { status }));
    const image = await mealImage("egyptian koshari", d);
    assert(image?.regular.startsWith("https://images.pexels.com/"), String(status));
    assertEquals(d.cache.size, 0);
  }
});

Deno.test("a food photo is taken and cached", async () => {
  const d = deps(() => Response.json({ photos: [{ alt: "a mountain lake", src: { landscape: "https://x/lake" } }, { alt: "a bowl of rice", src: { landscape: "https://x/rice", tiny: "https://x/t" } }] }));
  assertEquals(await mealImage("koshari", d), { regular: "https://x/rice", thumb: "https://x/t" });
  assertEquals(d.cache.size, 1);
});
