// يتحقق من توكن OIDC اللي Pub/Sub push بتبعته في Authorization: Bearer (RS256، مفاتيح جوجل العامة).
const JWKS_URL = "https://www.googleapis.com/oauth2/v3/certs";
const SKEW_S = 300;
const TTL_MS = 3_600_000;

export type OidcOpts = {
  audience: string;
  email: string;
  fetchFn?: typeof fetch;
  now?: () => number; // ms
};

let cache: { keys: JsonWebKey[]; at: number } | null = null;
export const _resetJwksCache = () => { cache = null; };

const b64 = (s: string) => Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const json = (s: string) => JSON.parse(new TextDecoder().decode(b64(s)));

async function jwks(f: typeof fetch, now: number, force: boolean): Promise<JsonWebKey[]> {
  if (!force && cache && now - cache.at < TTL_MS) return cache.keys;
  const r = await f(JWKS_URL);
  if (!r.ok) throw new Error("jwks_fetch_failed");
  cache = { keys: (await r.json()).keys ?? [], at: now };
  return cache.keys;
}

/** بيرجّع true لو التوكن سليم. أي فشل = false (ومبنطبعش التوكن أبداً). */
export async function verifyGoogleOidc(token: string, o: OidcOpts): Promise<boolean> {
  try {
    if (!o.audience || !o.email) return false;
    const f = o.fetchFn ?? fetch;
    const now = (o.now ?? Date.now)();
    const [h, p, s, extra] = token.split(".");
    if (!h || !p || !s || extra !== undefined) return false;
    const header = json(h);
    if (header.alg !== "RS256") return false;
    let jwk = (await jwks(f, now, false)).find((k) => (k as { kid?: string }).kid === header.kid);
    if (!jwk) jwk = (await jwks(f, now, true)).find((k) => (k as { kid?: string }).kid === header.kid); // تدوير مفاتيح
    if (!jwk) return false;
    const key = await crypto.subtle.importKey("jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
    const ok = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, b64(s), new TextEncoder().encode(`${h}.${p}`));
    if (!ok) return false;
    const c = json(p);
    const t = Math.floor(now / 1000);
    return (c.iss === "https://accounts.google.com" || c.iss === "accounts.google.com") &&
      c.aud === o.audience && c.email === o.email && c.email_verified === true &&
      typeof c.exp === "number" && c.exp + SKEW_S > t &&
      (c.iat === undefined || c.iat - SKEW_S <= t);
  } catch {
    return false;
  }
}

export type BillingAuthMode = "secret" | "both" | "oidc";

/** قرار التوثيق للويب هوك. used = الطريقة اللي نجحت (للّوج). */
export async function checkBillingAuth(a: {
  mode: string; secret: string; providedSecret: string; bearer: string; oidc: OidcOpts;
}): Promise<{ ok: boolean; used?: "oidc" | "secret" }> {
  const mode = a.mode === "both" || a.mode === "oidc" ? a.mode : "secret";
  if (mode !== "secret" && a.bearer && await verifyGoogleOidc(a.bearer, a.oidc)) return { ok: true, used: "oidc" };
  if (mode !== "oidc" && a.secret && a.providedSecret === a.secret) return { ok: true, used: "secret" };
  return { ok: false };
}
