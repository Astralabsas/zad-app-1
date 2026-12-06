import { assertEquals } from "jsr:@std/assert@1";
import { voiceCountry } from "./dialect.ts";
import { loadVoiceAccount, type VoiceAccountDb } from "./voiceAccount.ts";

function db(answer: (table: string) => Promise<{ data: unknown }>) {
  const asked: string[] = [];
  const client: VoiceAccountDb = {
    from: (table) => ({
      select: () => ({
        eq: () => ({
          maybeSingle: () => {
            asked.push(table);
            return answer(table);
          },
        }),
      }),
    }),
  };
  return { client, asked };
}

Deno.test("voice account: both reads are in flight before either answers", async () => {
  const release: Array<() => void> = [];
  const { client, asked } = db((table) =>
    new Promise((resolve) => release.push(() => resolve({ data: table === "zad_users" ? { country: "SA" } : { zad_voice: "male" } })))
  );
  const pending = loadVoiceAccount(client, "u1");
  await new Promise((r) => setTimeout(r, 0));
  assertEquals(asked.sort(), ["zad_customer_profile", "zad_users"]);
  release.forEach((r) => r());
  assertEquals(await pending, { country: voiceCountry("SA", undefined), voice: "male" });
});

Deno.test("voice account: the profile dialect wins over the account country", async () => {
  const { client } = db((table) => Promise.resolve({ data: table === "zad_users" ? { country: "EG" } : { dialect: "SA" } }));
  assertEquals((await loadVoiceAccount(client, "u1")).country, voiceCountry("EG", "SA"));
});

Deno.test("voice account: a failed read is the default, never a throw", async () => {
  const noProfile = db((table) =>
    table === "zad_users" ? Promise.resolve({ data: { country: "EG" } }) : Promise.reject(new Error("down"))
  );
  assertEquals(await loadVoiceAccount(noProfile.client, "u1"), { country: "EG", voice: "female" });
  const nothing = db(() => Promise.reject(new Error("down")));
  assertEquals(await loadVoiceAccount(nothing.client, "u1"), { country: null, voice: "female" });
});
