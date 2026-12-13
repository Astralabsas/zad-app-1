import { assertEquals } from "jsr:@std/assert@1";
import { _resetJwksCache, checkBillingAuth, verifyGoogleOidc } from "./googleOidc.ts";

const AUD = "https://x.supabase.co/functions/v1/zad-billing-webhook";
const EMAIL = "push@p.iam.gserviceaccount.com";
const NOW = 1_800_000_000_000;
const enc = (o: unknown) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const algo = { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" };
const pair = await crypto.subtle.generateKey(algo, true, ["sign", "verify"]) as CryptoKeyPair;
const other = await crypto.subtle.generateKey(algo, true, ["sign", "verify"]) as CryptoKeyPair;
const pub = { ...(await crypto.subtle.exportKey("jwk", pair.publicKey)), kid: "k1" };
const fakeFetch = (() => Promise.resolve(new Response(JSON.stringify({ keys: [pub] })))) as typeof fetch;
const opts = { audience: AUD, email: EMAIL, fetchFn: fakeFetch, now: () => NOW };

async function mint(over: Record<string, unknown> = {}, signer = pair.privateKey) {
  const t = NOW / 1000;
  const h = enc({ alg: "RS256", kid: "k1" });
  const p = enc({ iss: "https://accounts.google.com", aud: AUD, email: EMAIL, email_verified: true, iat: t, exp: t + 3600, ...over });
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", signer, new TextEncoder().encode(`${h}.${p}`)));
  return `${h}.${p}.${btoa(String.fromCharCode(...sig)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")}`;
}
const v = async (tok: string) => { _resetJwksCache(); return await verifyGoogleOidc(tok, opts); };

Deno.test("valid token passes", async () => {
  assertEquals(await v(await mint()), true);
  assertEquals(await v(await mint({ iss: "accounts.google.com" })), true);
});
Deno.test("bad claims fail", async () => {
  assertEquals(await v(await mint({ aud: "other" })), false);
  assertEquals(await v(await mint({ iss: "https://evil.com" })), false);
  assertEquals(await v(await mint({ email: "x@y.com" })), false);
  assertEquals(await v(await mint({ email_verified: false })), false);
  assertEquals(await v(await mint({ exp: NOW / 1000 - 400 })), false); // خارج الـ skew
  assertEquals(await v(await mint({ exp: NOW / 1000 - 100 })), true); // جوه الـ skew
});
Deno.test("bad signature / garbage fail", async () => {
  assertEquals(await v(await mint({}, other.privateKey)), false);
  assertEquals(await v("not.a.jwt"), false);
  assertEquals(await v(""), false);
});

Deno.test("auth mode matrix", async () => {
  const good = await mint();
  const run = async (mode: string, bearer: string, providedSecret: string) => {
    _resetJwksCache();
    return await checkBillingAuth({ mode, secret: "s3", providedSecret, bearer, oidc: opts });
  };
  assertEquals(await run("secret", "", "s3"), { ok: true, used: "secret" });
  assertEquals((await run("secret", good, "")).ok, false); // OIDC متجاهَل في secret
  assertEquals(await run("", "", "s3"), { ok: true, used: "secret" }); // default
  assertEquals(await run("both", good, ""), { ok: true, used: "oidc" });
  assertEquals(await run("both", "", "s3"), { ok: true, used: "secret" });
  assertEquals((await run("both", "bad", "wrong")).ok, false);
  assertEquals(await run("oidc", good, "s3"), { ok: true, used: "oidc" });
  assertEquals((await run("oidc", "", "s3")).ok, false); // ?secret= مرفوض
});
