// What a person typed reaches the other phone as typed: the family chat push, from familyPushText to the FCM request.
import { assertEquals } from "jsr:@std/assert@1";
import { familyPushText } from "./familyPush.ts";
import { pushToDevice } from "./push.ts";

const ACCOUNTS = [
  { name: "EG", ui_language: "ar", country: "EG" },
  { name: "SA", ui_language: "ar", country: "SA" },
  { name: "en", ui_language: "en", country: "SA" },
  { name: "tr", ui_language: "tr", country: "TR" },
];
const MESSAGES = ["أنا عايز حاجة دلوقتي", "سارة وافق", "دواءك قرب يخلص"];

function fakeSb(user: Record<string, string>) {
  const table = (name: string) => {
    const rows = name === "zad_fcm_tokens" ? [{ token: "t1" }] : [];
    const q: Record<string, unknown> = {
      select: () => q,
      eq: () => q,
      maybeSingle: () => Promise.resolve({ data: name === "zad_users" ? user : null }),
      then: (done: (v: unknown) => unknown) => done({ data: rows }),
    };
    return q;
  };
  return { from: table, rpc: () => Promise.resolve({ data: "Asia/Riyadh" }) };
}

async function sentToPhone(run: () => Promise<unknown>): Promise<Array<{ title: string; body: string }>> {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign"],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...der))}\n-----END PRIVATE KEY-----\n`;
  Deno.env.set("FIREBASE_SERVICE_ACCOUNT", JSON.stringify({ client_email: "a@b.c", private_key: pem, project_id: "p" }));
  const sent: Array<{ title: string; body: string }> = [];
  const real = globalThis.fetch;
  globalThis.fetch = ((url: string | URL | Request, init?: RequestInit) => {
    if (String(url).includes("fcm.googleapis.com")) sent.push(JSON.parse(String(init?.body)).message.data);
    return Promise.resolve(new Response(JSON.stringify({ access_token: "x" }), { status: 200 }));
  }) as typeof fetch;
  try {
    await run();
  } finally {
    globalThis.fetch = real;
    Deno.env.delete("FIREBASE_SERVICE_ACCOUNT");
  }
  return sent;
}

for (const account of ACCOUNTS) {
  Deno.test(`family chat push keeps the sender's words for a ${account.name} account`, async () => {
    for (const message of MESSAGES) {
      const text = familyPushText({ message, sender_id: "s1", alias: "حاجة" })!;
      const [got] = await sentToPhone(() =>
        pushToDevice(fakeSb(account) as never, "u1", text.title, text.body, { route: "family" }, false, false, undefined, [text.body, "حاجة"])
      );
      assertEquals(got.body, message);
      assertEquals(got.title.startsWith("حاجة "), true, got.title);
    }
  });
}
