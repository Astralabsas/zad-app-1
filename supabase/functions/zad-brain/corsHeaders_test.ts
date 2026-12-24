import { assertEquals } from "jsr:@std/assert@1";
import { CORS_HEADERS, STREAM_HEADERS } from "./corsHeaders.ts";

const label = (headers: Record<string, string>) => new Response("{}", { headers }).headers.get("content-type");

Deno.test("a reply says it is JSON, and the chat stream says only that it is a stream", () => {
  assertEquals(label(CORS_HEADERS), "application/json");
  assertEquals(label(STREAM_HEADERS), "text/event-stream");
});

Deno.test("no reply adds a second label in another letter case", async () => {
  for await (const f of Deno.readDir(new URL(".", import.meta.url))) {
    if (!f.name.endsWith(".ts") || f.name.endsWith("_test.ts")) continue;
    const src = await Deno.readTextFile(new URL(f.name, import.meta.url));
    assertEquals(/\.\.\.CORS_HEADERS,\s*"content-type"/.test(src), false, f.name);
  }
});
