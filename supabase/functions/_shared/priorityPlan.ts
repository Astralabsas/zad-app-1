export type Kind = "medicine" | "health" | "school" | "food" | "home" | "other";
export type FamilyEvent = {
  id: string;
  title: string;
  person: string;
  kind: Kind;
  start: string; // ISO
  end: string;   // ISO
  movable: boolean;
};
export type Plan = {
  clashes: [string, string][];
  keep: string[];
  move: { id: string; reason: string }[];
  summary: string;
};

const rankMap: Record<Kind, number> = {
  medicine: 0,
  health: 1,
  school: 2,
  food: 3,
  home: 4,
  other: 5,
};

function overlap(a: FamilyEvent, b: FamilyEvent): boolean {
  return a.start < b.end && b.start < a.end;
}

function arabicIndic(num: number): string {
  const map = ["٠","١","٢","٣","٤","٥","٦","٧","٨","٩"];
  return String(num).split("").map(d => map[+d] ?? d).join("");
}

export function priorityPlan(events: FamilyEvent[]): Plan {
  const n = events.length;
  const clashesSet = new Set<string>();
  const clashes: [string, string][] = [];

  // Determine clashes
  for (let i = 0; i < n; i++) {
    for (let j = i + 1; j < n; j++) {
      const a = events[i];
      const b = events[j];
      const isClash = (a.person === b.person && overlap(a, b)) ||
        (!a.movable && !b.movable && overlap(a, b));
      if (isClash) {
        const pair: [string, string] = a.id < b.id ? [a.id, b.id] : [b.id, a.id];
        const key = pair[0] + "|" + pair[1];
        if (!clashesSet.has(key)) {
          clashesSet.add(key);
          clashes.push(pair);
        }
      }
    }
  }

  // Sort clashes by first id then second (as required)
  clashes.sort((p1, p2) => {
    if (p1[0] !== p2[0]) return p1[0] < p2[0] ? -1 : 1;
    return p1[1] < p2[1] ? -1 : 1;
  });

  // Helper to get event by id
  const byId = new Map(events.map(e => [e.id, e]));

  // Determine processing order: sort clashes by winner rank then tie‑breakers
  const clashOrder = [...clashes].sort((pairA, pairB) => {
    const evA1 = byId.get(pairA[0])!;
    const evA2 = byId.get(pairA[1])!;
    const evB1 = byId.get(pairB[0])!;
    const evB2 = byId.get(pairB[1])!;

    const winnerA = decideWinner(evA1, evA2);
    const winnerB = decideWinner(evB1, evB2);

    const rankDiff = rankMap[winnerA.kind] - rankMap[winnerB.kind];
    if (rankDiff !== 0) return rankDiff;

    // not movable wins
    if (winnerA.movable !== winnerB.movable) {
      return winnerA.movable ? 1 : -1;
    }
    // earlier start
    if (winnerA.start !== winnerB.start) {
      return winnerA.start < winnerB.start ? -1 : 1;
    }
    // id asc
    return winnerA.id < winnerB.id ? -1 : 1;
  });

  const moved = new Set<string>();
  const moveList: { id: string; reason: string }[] = [];

  function decideWinner(a: FamilyEvent, b: FamilyEvent): FamilyEvent {
    const ra = rankMap[a.kind];
    const rb = rankMap[b.kind];
    if (ra !== rb) return ra < rb ? a : b;
    if (a.movable !== b.movable) return a.movable ? b : a; // not movable wins
    if (a.start !== b.start) return a.start < b.start ? a : b;
    return a.id < b.id ? a : b;
  }

  for (const [id1, id2] of clashOrder) {
    if (moved.has(id1) || moved.has(id2)) continue;
    const e1 = byId.get(id1)!;
    const e2 = byId.get(id2)!;
    const winner = decideWinner(e1, e2);
    const loser = winner.id === e1.id ? e2 : e1;

    // both not movable -> no move
    if (!e1.movable && !e2.movable) {
      continue;
    }

    // if loser not movable and winner movable -> move winner
    if (!loser.movable && winner.movable) {
      moved.add(winner.id);
      moveList.push({
        id: winner.id,
        reason: `${winner.title} مايتأجلش`,
      });
    } else {
      // move loser
      moved.add(loser.id);
      moveList.push({
        id: loser.id,
        reason: `${winner.title} أهم`,
      });
    }
  }

  // keep list: events not moved, sorted by start then id
  const keep = events
    .filter(e => !moved.has(e.id))
    .sort((a, b) => {
      if (a.start !== b.start) return a.start < b.start ? -1 : 1;
      return a.id < b.id ? -1 : 1;
    })
    .map(e => e.id);

  // sort move list by original start then id
  moveList.sort((a, b) => {
    const ea = byId.get(a.id)!;
    const eb = byId.get(b.id)!;
    if (ea.start !== eb.start) return ea.start < eb.start ? -1 : 1;
    return ea.id < eb.id ? -1 : 1;
  });

  const C = clashes.length;
  const M = moveList.length;
  let summary: string;
  if (C === 0) {
    summary = "مفيش تعارض.";
  } else if (M === 0) {
    summary = `${arabicIndic(C)} تعارض، ومحتاج قرارك.`;
  } else {
    summary = `${arabicIndic(C)} تعارض، هنأجل ${arabicIndic(M)}.`;
  }

  return {
    clashes,
    keep,
    move: moveList,
    summary,
  };
}
