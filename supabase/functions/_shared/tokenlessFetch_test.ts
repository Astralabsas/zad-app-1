import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { tokenlessFetch } from "./tokenlessFetch.ts";

Deno.test("a network error keeps its text and loses the token", async () => {
  const down: typeof fetch = (url) => Promise.reject(new TypeError(`error sending request for url (${url})`));
  const e = await assertRejects(() => tokenlessFetch("123:SECRET", down)("https://api.telegram.org/bot123:SECRET/getMe"), Error);
  assertEquals(e.message, "error sending request for url (https://api.telegram.org/bot<token>/getMe)");
});

Deno.test("a reply passes through untouched", async () => {
  const res = await tokenlessFetch("t", () => Promise.resolve(new Response("ok")))("https://x/t");
  assertEquals(await res.text(), "ok");
});
