import { assert, assertEquals } from "jsr:@std/assert@1";
import { handleStoreArrival } from "./storeArrival.ts";

/** Every query on a table answers with its rows; the saved task is kept so the message can be read. */
function fake(meds: Record<string, unknown>[]) {
  const filters: string[] = [];
  const sb = {
    from(table: string) {
      const rows = table === "zad_pharmacy_items" ? meds : [];
      // deno-lint-ignore no-explicit-any
      const q: any = {
        then: (f: (v: unknown) => unknown) => Promise.resolve({ data: rows, error: null }).then(f),
        single: () => Promise.resolve({ data: { id: "t1" }, error: null }),
        maybeSingle: () => Promise.resolve({ data: null, error: null }),
      };
      for (const m of ["select", "eq", "gt", "gte", "in", "or", "not", "is", "order", "limit", "insert", "update", "lte", "lt"]) {
        q[m] = (...a: unknown[]) => (filters.push(`${table}.${m}(${a.join(",")})`), q);
      }
      return q;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
  };
  // deno-lint-ignore no-explicit-any
  return { sb: sb as any, filters };
}

const low = { name: "كونكور", for_person: "جدو", remaining_quantity: 2, daily_dose_count: 1, units_per_dose: 1 };

Deno.test("next to the pharmacy: says whose medicine it is and how long it lasts, once", async () => {
  const { sb, filters } = fake([low, { ...low, name: "بنادول", for_person: null, remaining_quantity: 60 }]);
  const res = await (await handleStoreArrival(sb, "u1", {
    category: "pharmacy", store_name: "صيدلية العزبي", client_items: ["كونكور"],
  })).json();
  assertEquals(res.items, 1);
  assert(res.body.includes("كونكور (جدو): فاضله يومين"), res.body);
  assert(!res.body.includes("بنادول"));
  assert(filters.includes("zad_pharmacy_items.eq(user_id,u1)"));
});

Deno.test("nothing running low: no message", async () => {
  const { sb } = fake([{ ...low, remaining_quantity: 60 }]);
  const res = await (await handleStoreArrival(sb, "u1", { category: "pharmacy", store_name: "صيدلية العزبي" })).json();
  assertEquals([res.sent, res.reason], [false, "nothing_missing"]);
});
