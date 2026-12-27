export const INTENTS = [
  "buy",
  "clash",
  "travel",
  "money",
  "month_end",
  "health",
  "worry",
  "tired",
  "family",
  "stock",
  "why_not_told",
  "web",
  "none",
] as const;
export type Intent = typeof INTENTS[number];

export function routerPrompt(message: string): string {
  const meanings: Record<Intent, string> = {
    buy: "thinking about buying something",
    clash: "two events at the same time",
    travel: "trip or flight",
    money: "balance/spending question",
    month_end: "will money last until payday",
    health: "medicine/symptoms/doctor",
    worry: "anxious or stressed",
    tired: "exhausted/overloaded",
    family: "about a family member's tasks or school",
    stock: "food or pantry",
    why_not_told: "asks why Zad did not notify",
    web: "wants info from the internet",
    none: "no relevant intent",
  };

  const list = INTENTS.map((i) => `${i} = ${meanings[i]}`).join("\n");
  const trimmed = message.slice(0, 500);
  return `You are an intent router. Choose up to three intents from the following list that best describe the user's request.\n${list}\nReply ONLY with a JSON array of at most 3 intents from the list.\nMessage:\n${trimmed}`;
}

export function parseIntents(reply: string): Intent[] {
  const match = reply.match(/\[.*?\]/s);
  if (!match) return [];

  let parsed: unknown;
  try {
    parsed = JSON.parse(match[0]);
  } catch {
    return [];
  }

  if (!Array.isArray(parsed)) return [];

  const seen = new Set<string>();
  const result: Intent[] = [];

  for (const item of parsed) {
    if (typeof item !== "string") continue;
    const lowered = item.toLowerCase().trim() as Intent;
    if (!INTENTS.includes(lowered as any)) continue;
    if (seen.has(lowered)) continue;
    seen.add(lowered);
    result.push(lowered);
    if (result.length === 3) break;
  }

  // handle "none"
  if (result.length > 1) {
    const noneIdx = result.indexOf("none");
    if (noneIdx !== -1) result.splice(noneIdx, 1);
  }

  return result;
}

export function toolsFor(intents: Intent[]): string[] {
  const mapping: Record<Intent, string[]> = {
    buy: ["buy_talk"],
    clash: ["priority_plan"],
    travel: [],
    money: ["month_end"],
    month_end: ["month_end"],
    health: [],
    worry: [],
    tired: [],
    family: [],
    stock: [],
    why_not_told: ["quiet_reason"],
    web: ["web_search"],
    none: [],
  };

  const seen = new Set<string>();
  const tools: string[] = [];

  for (const intent of intents) {
    const arr = mapping[intent] ?? [];
    for (const tool of arr) {
      if (!seen.has(tool)) {
        seen.add(tool);
        tools.push(tool);
      }
    }
  }

  return tools;
}
