import { assertEquals } from "jsr:@std/assert@1";

Deno.env.set("SUPABASE_URL", "http://localhost:1");
Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-key-123");
const { handle } = await import("./index.ts");

const post = (auth?: string) =>
  handle(
    new Request("http://x/", {
      method: "POST",
      headers: auth ? { Authorization: auth } : {},
      body: JSON.stringify({ updates: [] }),
    }),
  );

Deno.test("POST without a header is 401", async () => {
  assertEquals((await post()).status, 401);
});

Deno.test("POST with a wrong key is 401", async () => {
  assertEquals((await post("Bearer anon-key")).status, 401);
});

Deno.test("POST with the service key proceeds (empty updates -> 400)", async () => {
  assertEquals((await post("Bearer service-key-123")).status, 400);
});
