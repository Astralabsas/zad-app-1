// ما خلص من الشات ينزل القايمة مرة، بالسلعة، ومن غير تكرار.
import { assertEquals } from "jsr:@std/assert@1";
import { listWhatRanOut } from "./ranOut.ts";

function db(pantry: unknown[], open: unknown[], occasional: string[] = []) {
  const answer = (data: unknown[]) => {
    const q: any = {
      then: (ok: (v: unknown) => unknown) => ok({ data, error: null }),
    };
    for (const m of ["select", "or", "eq", "limit"]) q[m] = () => q;
    return q;
  };
  return {
    from: (table: string) =>
      table === "family_members"
        ? { select: () => ({ eq: () => ({ eq: () => ({ limit: () => ({ maybeSingle: () => Promise.resolve({ data: null, error: null }) }) }) }) }) }
        : answer(table === "zad_inventory" ? pantry : open),
    rpc: () => Promise.resolve({ data: occasional, error: null }),
  } as any;
}

async function run(pantry: unknown[], open: unknown[], item: string, occasional: string[] = []) {
  const added: string[] = [];
  const line = await listWhatRanOut(db(pantry, open, occasional), "u", { source: "chat", runId: "r" } as any, "consume_item", {}, item, (...a) => {
    added.push(...a[5].map((l) => l.item_name));
    return Promise.resolve({ added: a[5].map((l) => ({ id: "1", ...l })), refusal: null });
  });
  return { line, added };
}

Deno.test("what ran out goes on the list once", async () => {
  assertEquals(await run([{ item_name: "جبنة رومي", quantity: 0 }], [], "جبنة رومي"), { line: "جبنة رومي", added: ["جبنة رومي"] });
  assertEquals((await run([{ item_name: "جبنة رومي", quantity: 0 }], [{ item_name: "جبنه رومي دومتي" }], "جبنة رومي")).added, []);
});

Deno.test("another brand still in the house, or only running low, adds nothing", async () => {
  const water = [{ item_name: "ماء إيلان", quantity: 0 }, { item_name: "مياه نستله", quantity: 3 }];
  assertEquals((await run(water, [], "ماء إيلان")).added, []);
  assertEquals((await run([{ item_name: "لبن", quantity: 1, low_stock_threshold: 2 }], [], "لبن")).added, []);
});

Deno.test("a different variant on the list does not stand in, and an occasional item is not added", async () => {
  assertEquals((await run([{ item_name: "رز بسمتي", quantity: 0 }], [{ item_name: "رز أبيض" }], "رز بسمتي")).added, ["رز بسمتي"]);
  assertEquals((await run([{ item_name: "رنجة", quantity: 0 }], [], "رنجة", ["رنجة"])).added, []);
});

Deno.test("ran-out marks its add automatic so recently removed items stay removed", async () => {
  const seen: Array<{ item_name: string; quantity: number; automatic?: boolean }> = [];
  const line = await listWhatRanOut(
    db([{ item_name: "جبنة رومي", quantity: 0 }], []),
    "u", { source: "chat", runId: "r" } as any, "consume_item", {}, "جبنة رومي",
    (...a) => {
      seen.push(...a[5]);
      return Promise.resolve({ added: [], refusal: null });
    },
  );
  assertEquals(seen, [{ item_name: "جبنة رومي", quantity: 1, automatic: true }]);
  assertEquals(line, null);
});
