export interface AgentQuestion {
  fromAlias: string;
  domain: string;
  text: string;
}

export interface Fact {
  note: string;
  source: string;
  at: string; /* ISO */
}

export type AgentAnswer =
  | { kind: "answer"; text: string; facts: Fact[] }
  | { kind: "ask_owner"; reason: "not_allowed" | "no_facts" };

export function answerFromScope(
  _q: AgentQuestion,
  allowed: boolean,
  facts: Fact[],
): AgentAnswer {
  if (!allowed) {
    return { kind: "ask_owner", reason: "not_allowed" };
  }

  const validFacts = facts.filter((f) => f.note.trim().length > 0);

  if (validFacts.length === 0) {
    return { kind: "ask_owner", reason: "no_facts" };
  }

  const sortedFacts = [...validFacts].sort((a, b) => {
    const timeA = new Date(a.at).getTime();
    const timeB = new Date(b.at).getTime();
    const isAValid = !isNaN(timeA);
    const isBValid = !isNaN(timeB);

    if (isAValid && isBValid) return timeB - timeA;
    if (isAValid && !isBValid) return -1;
    if (!isAValid && isBValid) return 1;
    return 0;
  });

  const topFacts = sortedFacts.slice(0, 3);
  const notes = topFacts.map((f) => f.note.trim()).join("، ");
  const newestSource = topFacts[0].source;

  return {
    kind: "answer",
    text: `${notes} (من ${newestSource})`,
    facts: topFacts,
  };
}
