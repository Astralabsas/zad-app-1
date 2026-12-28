import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { oneReadFetch } from "./oneRead.ts";

const REST = "http://db/rest/v1/";

function fake(status = 200) {
  const calls: string[] = [];
  const base = ((input: string | URL | Request) => {
    calls.push(String(input));
    return Promise.resolve(new Response(`{"n":${calls.length}}`, { status }));
  }) as typeof fetch;
  return { calls, base };
}

/** Each request waits until the test releases it. */
function held() {
  const pending: ((r: Response) => void)[] = [];
  const base = (() => new Promise<Response>((r) => pending.push(r))) as typeof fetch;
  return { pending, base };
}

Deno.test("the same read twice is one request, and each caller reads the body", async () => {
  const f = fake();
  const get = oneReadFetch(f.base);
  assertEquals(await (await get(REST + "zad_users?id=eq.1")).json(), { n: 1 });
  assertEquals(await (await get(REST + "zad_users?id=eq.1")).json(), { n: 1 });
  assertEquals(f.calls.length, 1);
});

Deno.test("reads in flight share one request", async () => {
  const h = held();
  const get = oneReadFetch(h.base);
  const both = Promise.all([get(REST + "a"), get(REST + "a")]);
  assertEquals(h.pending.length, 1);
  h.pending[0](new Response("x"));
  assertEquals(await Promise.all((await both).map((r) => r.text())), ["x", "x"]);
});

Deno.test("a different URL, body or header is a different read", async () => {
  const f = fake();
  const get = oneReadFetch(f.base);
  const rpc = REST + "rpc/zad_budget_state";
  await get(rpc, { method: "POST", body: '{"p_user":1}' });
  await get(rpc, { method: "POST", body: '{"p_user":1}' });
  await get(rpc, { method: "POST", body: '{"p_user":2}' });
  await get(REST + "a");
  await get(REST + "b");
  for (const h of ["Authorization", "Accept", "Accept-Profile", "Prefer", "Range"]) await get(REST + "a", { headers: { [h]: "x" } });
  assertEquals(f.calls.length, 2 + 2 + 5);
});

Deno.test("anything that is not a listed read empties the memory", async () => {
  const others: [string, string][] = [
    [REST + "a", "POST"],
    [REST + "a", "PATCH"],
    [REST + "a", "DELETE"],
    [REST + "rpc/zad_commit_intent", "POST"],
    ["http://db/auth/v1/admin/users/1", "GET"],
    ["http://db/functions/v1/x", "POST"],
  ];
  for (const [url, method] of others) {
    const f = fake();
    const get = oneReadFetch(f.base);
    await get(REST + "a");
    await get(url, { method, body: "{}" });
    await get(url, { method, body: "{}" });
    await get(REST + "a");
    assertEquals(f.calls.length, 4, `${method} ${url}`);
  }
});

Deno.test("a read that began before a write ended is not served after it", async () => {
  const h = held();
  const get = oneReadFetch(h.base);
  const before = get(REST + "a");
  const write = get(REST + "a", { method: "PATCH", body: "{}" });
  const during = get(REST + "a");
  assertEquals(h.pending.length, 3);
  h.pending[1](new Response("written"));
  await write;
  const after = get(REST + "a");
  assertEquals(h.pending.length, 4);
  for (const i of [0, 2, 3]) h.pending[i](new Response(String(i)));
  assertEquals(await (await before).text(), "0");
  assertEquals(await (await during).text(), "2");
  assertEquals(await (await after).text(), "3");
});

Deno.test("a failed answer or a thrown error is not remembered", async () => {
  const f = fake(500);
  const get = oneReadFetch(f.base);
  await get(REST + "a");
  await get(REST + "a");
  assertEquals(f.calls.length, 2);

  let n = 0;
  const broken = oneReadFetch((() => (n++, Promise.reject(new Error("down")))) as typeof fetch);
  await assertRejects(() => broken(REST + "a"));
  await assertRejects(() => broken(REST + "a"));
  assertEquals(n, 2);
});

Deno.test("a request with a signal is passed through, and two instances share nothing", async () => {
  const f = fake();
  const get = oneReadFetch(f.base);
  const signal = new AbortController().signal;
  await get(REST + "a", { signal });
  await get(REST + "a", { signal });
  await get(REST + "a");
  await oneReadFetch(f.base)(REST + "a");
  assertEquals(f.calls.length, 4);
});
