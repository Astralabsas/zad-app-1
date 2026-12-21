// م١.٩ closing test: the same question and the same button in Telegram and in the app give the same
// result. Buttons: both entries (the Telegram callback and the brain's answer_member_request tool)
// are driven against one recording port and must make the same DB call and say the same thing.
// Text: Telegram's turn is the same agent_turn the app posts, and its confirm button posts the same
// agent_confirm; the bot owns no copy of the errand answer logic.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { answerErrandCallback, execAnswerMemberRequest, type RequestAnswerPort, type RequestRow } from "../zad-brain/execMemberHandoff.ts";
import { agentTurnPayload } from "./turnPayload.ts";

async function withMesh<T>(run: () => Promise<T>): Promise<T> {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try { return await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
}

function recorder(reroutedTo?: string) {
  const calls: unknown[][] = [];
  const row: RequestRow = { id: "req-1", status: "delivered", from_user_id: "u-mama", family_id: "fam", payload: { message: "هات لبن" } };
  const p: RequestAnswerPort = {
    get: async (id, u) => (id === row.id && u === "u-ahmed" ? row : null),
    answer: async (id, u, accept) => {
      calls.push(["zad_errand_answer_service", id, u, accept]);
      return { ok: true, status: accept ? "accepted" : "declined", ...(!accept && reroutedTo !== undefined ? { rerouted_to: reroutedTo } : {}) };
    },
    name: async () => "أحمد",
    notify: async (u, title, body) => { calls.push(["notify", u, title, body]); },
  };
  return { p, calls };
}

const strip = (s: string) => s.replace(/^(accepted|declined): /, "");

for (const [label, data, accept, rerouted] of [
  ["errand accept", "er:req-1:a", true, undefined],
  ["errand decline, rerouted", "er:req-1:d", false, "علي"],
  ["errand decline, nobody left", "er:req-1:d", false, undefined],
] as const) {
  Deno.test(`button parity: ${label} = same rpc, same notice, same reply in Telegram and the app`, () => withMesh(async () => {
    const tg = recorder(rerouted), app = recorder(rerouted);
    const tgReply = await answerErrandCallback(data, "u-ahmed", tg.p);
    const appReply = await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept }, app.p);
    assertEquals(tg.calls[0], ["zad_errand_answer_service", "req-1", "u-ahmed", accept]);
    assertEquals(tg.calls, app.calls);
    assertEquals(tgReply, strip(appReply));
  }));
}

Deno.test("button parity: a stranger's or a replayed press gets the app's refusal, nothing written", () => withMesh(async () => {
  const tg = recorder(), app = recorder();
  assertEquals(await answerErrandCallback("er:req-1:a", "u-ali", tg.p), strip(await execAnswerMemberRequest("u-ali", { id: "req-1", accept: true }, app.p)));
  assertEquals([tg.calls, app.calls], [[], []]);
}));

Deno.test("text parity: Telegram free text is the app's agent_turn, only the source label differs", () => {
  const p = agentTurnPayload({ userId: "u", message: "صرفت كام النهارده", history: [], confirmWrites: false });
  assertEquals([p.action, p.source, p.message, p.user_id], ["agent_turn", "telegram", "صرفت كام النهارده", "u"]);
});

Deno.test("the bot has no errand/permission answer logic of its own; confirm goes to zad-brain agent_confirm", () => {
  const src = Deno.readTextFileSync(new URL("./index.ts", import.meta.url));
  assert(!src.includes("zad_errand_answer"), "errand answers must go through execAnswerMemberRequest");
  assert(src.includes('action: "agent_confirm"') && src.includes("answerErrandCallback(data, userId, supabaseRequestAnswerPort(sb))"));
});
