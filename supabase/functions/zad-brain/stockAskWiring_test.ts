import { assertEquals } from "jsr:@std/assert@1";
import { stockAskEnabled } from "./stockAskWiring.ts";

Deno.test("stockAskEnabled: off by default, on for 1/true/on", () => {
  assertEquals(stockAskEnabled(() => undefined), false);
  assertEquals(stockAskEnabled(() => "0"), false);
  for (const v of ["1", "true", "ON"]) assertEquals(stockAskEnabled(() => v), true);
});
