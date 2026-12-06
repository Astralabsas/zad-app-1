import { assert, assertEquals } from "jsr:@std/assert@1";
import { HIT_TTL_MS, type DishImageRow, type DishImageStore, lookupDishImage, MISS_TTL_MS, normalizeDishName, pickPhoto } from "./dishImage.ts";

const PHOTO = {
  photos: [
    { url: "https://www.pexels.com/photo/a-1/", photographer: "Daria", photographer_url: "https://www.pexels.com/@daria",
      src: { landscape: "https://images.pexels.com/a-l.jpg", tiny: "https://images.pexels.com/a-t.jpg" } },
  ],
};

function memStore(seed: DishImageRow[] = []) {
  const rows = new Map(seed.map((r) => [r.name_key, r]));
  const store: DishImageStore = {
    get: (k) => Promise.resolve(rows.get(k) ?? null),
    put: (r) => { rows.set(r.name_key, r); return Promise.resolve(); },
  };
  return { store, rows };
}

function fakeFetch(body: unknown, status = 200) {
  const calls: Array<{ url: string; auth: string | null }> = [];
  const fn = ((url: string, init?: RequestInit) => {
    calls.push({ url, auth: new Headers(init?.headers).get("Authorization") });
    return Promise.resolve(new Response(JSON.stringify(body), { status }));
  }) as typeof fetch;
  return { fn, calls };
}

Deno.test("normalizeDishName: lowercase, trimmed, spaces collapsed, capped, empty is empty", () => {
  assertEquals(normalizeDishName("  Chicken   KABSA "), "chicken kabsa");
  assertEquals(normalizeDishName(null), "");
  assertEquals(normalizeDishName("   "), "");
  assertEquals(normalizeDishName("x".repeat(300)).length, 120);
});

Deno.test("pickPhoto keeps credit, skips photos without credit or https", () => {
  assertEquals(pickPhoto(PHOTO)?.photographer, "Daria");
  assertEquals(pickPhoto(PHOTO)?.photo_url, "https://www.pexels.com/photo/a-1/");
  assertEquals(pickPhoto({ photos: [{ url: "https://p/", src: { landscape: "http://x/a.jpg" }, photographer: "A" }] }), null);
  assertEquals(pickPhoto({ photos: [{ url: "https://p/", src: { landscape: "https://x/a.jpg" } }] }), null);
  assertEquals(pickPhoto({}), null);
});

Deno.test("cache miss calls Pexels with the raw key header, then stores the hit with credit", async () => {
  const { store, rows } = memStore();
  const { fn, calls } = fakeFetch(PHOTO);
  const out = await lookupDishImage(" كشري ", { store, apiKey: "KEY", fetchFn: fn, now: () => 1_000 });
  assertEquals(out?.photographer, "Daria");
  assertEquals(calls.length, 1);
  assertEquals(calls[0].auth, "KEY");
  assert(calls[0].url.startsWith("https://api.pexels.com/v1/search"));
  const row = rows.get("كشري")!;
  assertEquals(row.found, true);
  assertEquals(row.photographer_url, "https://www.pexels.com/@daria");
});

Deno.test("cache hit inside the TTL does not call Pexels; expired hit does", async () => {
  const t0 = Date.parse("2026-12-01T00:00:00Z");
  const { store } = memStore();
  const a = fakeFetch(PHOTO);
  await lookupDishImage("pizza", { store, apiKey: "K", fetchFn: a.fn, now: () => t0 });
  const b = fakeFetch(PHOTO);
  const hit = await lookupDishImage("Pizza", { store, apiKey: "K", fetchFn: b.fn, now: () => t0 + HIT_TTL_MS - 1 });
  assertEquals(hit?.photographer, "Daria");
  assertEquals(b.calls.length, 0);
  const c = fakeFetch(PHOTO);
  await lookupDishImage("pizza", { store, apiKey: "K", fetchFn: c.fn, now: () => t0 + HIT_TTL_MS + 1 });
  assertEquals(c.calls.length, 1);
});

Deno.test("no result is negative-cached with the shorter TTL", async () => {
  const t0 = Date.parse("2026-12-01T00:00:00Z");
  const { store, rows } = memStore();
  const a = fakeFetch({ photos: [] });
  assertEquals(await lookupDishImage("طبق غريب", { store, apiKey: "K", fetchFn: a.fn, now: () => t0 }), null);
  assertEquals(rows.get("طبق غريب")?.found, false);
  const b = fakeFetch(PHOTO);
  assertEquals(await lookupDishImage("طبق غريب", { store, apiKey: "K", fetchFn: b.fn, now: () => t0 + MISS_TTL_MS - 1 }), null);
  assertEquals(b.calls.length, 0);
  assert(MISS_TTL_MS < HIT_TTL_MS);
  const c = fakeFetch(PHOTO);
  assertEquals((await lookupDishImage("طبق غريب", { store, apiKey: "K", fetchFn: c.fn, now: () => t0 + MISS_TTL_MS + 1 }))?.photographer, "Daria");
  assertEquals(c.calls.length, 1);
});

Deno.test("no key: null, no fetch, nothing cached, no throw", async () => {
  const { store, rows } = memStore();
  const { fn, calls } = fakeFetch(PHOTO);
  assertEquals(await lookupDishImage("كشري", { store, apiKey: "", fetchFn: fn }), null);
  assertEquals(calls.length, 0);
  assertEquals(rows.size, 0);
});

Deno.test("empty name: null; Pexels failure (429 / throw) is null and is not cached as a miss", async () => {
  const { store, rows } = memStore();
  assertEquals(await lookupDishImage("  ", { store, apiKey: "K", fetchFn: fakeFetch(PHOTO).fn }), null);
  assertEquals(await lookupDishImage("كشري", { store, apiKey: "K", fetchFn: fakeFetch({}, 429).fn }), null);
  const boom = (() => Promise.reject(new Error("net"))) as typeof fetch;
  assertEquals(await lookupDishImage("كشري", { store, apiKey: "K", fetchFn: boom }), null);
  assertEquals(rows.size, 0);
});

Deno.test("a broken cache does not break the lookup", async () => {
  const store: DishImageStore = { get: () => Promise.reject(new Error("db")), put: () => Promise.reject(new Error("db")) };
  const out = await lookupDishImage("كشري", { store, apiKey: "K", fetchFn: fakeFetch(PHOTO).fn });
  assertEquals(out?.photographer, "Daria");
});
