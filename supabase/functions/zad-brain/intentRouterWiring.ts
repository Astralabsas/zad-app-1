// 4.21: راوتر نية رخيص (Groq، ١٢٠٠ms) يزوّد الأدوات المعروضة فوق الريجكس. خلف ZAD_INTENT_ROUTER (مقفول).
// أي خطأ أو مهلة ⇒ [] والريجكس لوحده زي الأول. كل أداة بتحترم فلاجها هنا. بنسجّل النيات بس (من غير نص الرسالة).
import { groqKeys } from "../_shared/keyPool.ts";
import { parseIntents, routerPrompt, toolsFor } from "../_shared/intentRoute.ts";
import { attentionCapEnabled } from "../_shared/attentionCap.ts";
import { buyTalkEnabled } from "./quietBuyTools.ts";
import { priorityPlanEnabled } from "./priorityPlanTool.ts";

export const intentRouterEnabled = (get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean => get("ZAD_INTENT_ROUTER") === "1";

export const ROUTER_TIMEOUT_MS = 1200;

/** Tools whose own flag is off are never offered. shortcut: month_end isn't on main yet, the caller drops names missing from CHAT_TOOLS. */
const FLAG: Record<string, () => boolean> = {
  buy_talk: buyTalkEnabled, priority_plan: priorityPlanEnabled, quiet_reason: attentionCapEnabled,
};

export type RouterCall = (prompt: string, signal: AbortSignal) => Promise<string>;

const groqCall: RouterCall = async (prompt, signal) => {
  const keys = groqKeys((n) => Deno.env.get(n));
  if (!keys.length) throw new Error("no groq key");
  const res = await fetch("https://api.groq.com/openai/v1/chat/completions", {
    method: "POST", signal,
    headers: { "content-type": "application/json", authorization: `Bearer ${keys[Math.floor(Math.random() * keys.length)]}` },
    body: JSON.stringify({
      model: Deno.env.get("ZAD_GROQ_TEXT_MODEL") ?? "openai/gpt-oss-120b",
      messages: [{ role: "user", content: prompt }], max_tokens: 30, temperature: 0, reasoning_effort: "low",
    }),
  });
  if (!res.ok) throw new Error(`groq ${res.status}`);
  return String((await res.json())?.choices?.[0]?.message?.content ?? "");
};

export async function routedTools(
  message: string, call: RouterCall = groqCall, enabled = intentRouterEnabled(),
): Promise<string[]> {
  if (!enabled) return [];
  const ctl = new AbortController();
  const timer = setTimeout(() => ctl.abort(), ROUTER_TIMEOUT_MS);
  try {
    const intents = parseIntents(await Promise.race([
      call(routerPrompt(message), ctl.signal),
      new Promise<string>((_, rej) => ctl.signal.addEventListener("abort", () => rej(new Error("timeout")))),
    ]));
    console.log(`[intent_router] ${JSON.stringify(intents)}`);
    return toolsFor(intents).filter((t) => (FLAG[t]?.() ?? true));
  } catch (e) {
    console.warn("[intent_router] fallback to regex:", (e as Error).message);
    return [];
  } finally { clearTimeout(timer); }
}
