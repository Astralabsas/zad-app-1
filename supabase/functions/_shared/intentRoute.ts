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

const INTENT_TOOLS: Record<Intent, string[]> = {
  buy: ["buy_talk"],
  clash: ["priority_plan"],
  month_end: ["month_end"],
  money: ["month_end"],
  why_not_told: ["quiet_reason"],
  web: ["web_search"],
  travel: [],
  health: [],
  worry: [],
  tired: [],
  family: [],
  stock: [],
  none: [],
};

export function routerPrompt(message: string): string {
  const cut = message.slice(0, 500);
  return `Classify the user message into up to 3 intents from this list:
- buy: thinking about buying something
- clash: two events at the same time
- travel: trip or flight
- money: balance/spending question
- month_end: will money last until payday
- health: medicine/symptoms/doctor
- worry: anxious or stressed
- tired: exhausted/overloaded
- family: about a family member's tasks or school
- stock: food or pantry
- why_not_told: asks why Zad did not notify
- web: wants info from the internet
- none: does not match any of the above

Reply ONLY with a JSON array of at most 3 intents from the list.

Message:
${cut}`;
}

export function parseIntents(reply: string): Intent[] {
  try {
    const match = reply.match(/\[[\s\S]*?\]/);
    if (!match) return [];
    const parsed = JSON.parse(match[0]);
    if (!Array.isArray(parsed)) return [];

    const validSet = new Set<string>(INTENTS);
    const seen = new Set<Intent>();
    const result: Intent[] = [];

    for (const item of parsed) {
      if (typeof item !== "string") continue;
      const normalized = item.trim().toLowerCase();
      if (validSet.has(normalized)) {
        const intent = normalized as Intent;
        if (!seen.has(intent)) {
          seen.add(intent);
          result.push(intent);
        }
      }
    }

    let filtered = result;
    if (filtered.includes("none") && filtered.length > 1) {
      filtered = filtered.filter((i) => i !== "none");
    }

    return filtered.slice(0, 3);
  } catch {
    return [];
  }
}

export function toolsFor(intents: Intent[]): string[] {
  const result: string[] = [];
  const seen = new Set<string>();
  for (const intent of intents) {
    const tools = INTENT_TOOLS[intent] ?? [];
    for (const tool of tools) {
      if (!seen.has(tool)) {
        seen.add(tool);
        result.push(tool);
      }
    }
  }
  return result;
}
