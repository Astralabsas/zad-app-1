import { assertEquals } from "jsr:@std/assert@1";
import { shareArrivalSignal } from "./storeArrival.ts";

Deno.test("a pharmacy arrival sends the shop's point and name, nothing about the customer", async () => {
  const sent: unknown[] = [];
  const call = (action: string, payload: unknown, userId: string) => {
    sent.push([action, payload, userId]);
    return Promise.resolve({ ok: true });
  };
  await shareArrivalSignal("u", "صيدلية", { store_lat: 30, store_lon: 31 }, call);
  await shareArrivalSignal("u", "صيدلية", {}, call);
  assertEquals(sent, [["pharmacy_signal", { kind: "visited", pharmacy: "صيدلية", lat: 30, lon: 31 }, "u"]]);
});
