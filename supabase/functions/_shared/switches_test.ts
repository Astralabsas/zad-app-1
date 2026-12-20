import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { switchOn } from "./switches.ts";

Deno.test("switchOn: the code's value, a secret overrides it, an unknown name is off", () => {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  try {
    Deno.env.delete("ZAD_FAMILY_MESH");
    assertEquals(switchOn("ZAD_FAMILY_MESH"), true);
    Deno.env.set("ZAD_FAMILY_MESH", "0");
    assertEquals(switchOn("ZAD_FAMILY_MESH"), false);
    assertEquals(switchOn("ZAD_NO_SUCH_SWITCH"), false);
  } finally {
    before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before);
  }
});
