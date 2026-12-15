import { assertEquals } from "jsr:@std/assert";
import { pickHits } from "./execStoresPlans.ts";

Deno.test("pickHits drops login pages and keeps one hit per host, max 3", () => {
  const h = (title: string, url: string) => ({ title, url, snippet: "s" });
  const out = pickHits([
    h("A", "https://www.a.com/x"), h("A2", "https://a.com/y"), h("Login", "https://b.com/login"),
    h("C", "https://c.com"), h("D", "https://d.com"), h("E", "https://e.com"),
  ]);
  assertEquals(out.map((x) => x.title), ["A", "C", "D"]);
});
