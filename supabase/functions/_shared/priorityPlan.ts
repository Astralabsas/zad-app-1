export type Kind = "medicine" | "health" | "school" | "food" | "home" | "other";

export type FamilyEvent = {
  id: string;
  title: string;
  person: string;
  kind: Kind;
  start: string;
  end: string;
  movable: boolean;
};

export type Plan = {
  clashes: [string, string][]; // id pairs whose [start,end) overlap AND share the same person, OR overlap at all when both are not movable; each pair once, sorted by first id then second
  keep: string[]; // ids kept, in start order
  move: { id: string; reason: string }[]; // ids moved, in start order
  summary: string; // Arabic, see rules
};

const KIND_RANK: Record<Kind, number> = {
  medicine: 0,
  health: 1,
  school: 2,
  food: 3,
  home: 4,
  other: 5,
};

function compareEvents(a: FamilyEvent, b: FamilyEvent): number {
  if (KIND_RANK[a.kind] !== KIND_RANK[b.kind]) {
    return KIND_RANK[a.kind] - KIND_RANK[b.kind];
  }
  if (a.movable !== b.movable) {
    return a.movable ? 1 : -1;
  }
  const timeA = new Date(a.start).getTime();
  const timeB = new Date(b.start).getTime();
  if (timeA !== timeB) {
    return timeA - timeB;
  }
  return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
}

function toArabicIndic(num: number): string {
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/\d/g, (d) => arabicDigits[Number(d)]);
}

export function priorityPlan(events: FamilyEvent[]): Plan {
  const clashPairs: [string, string][] = [];
  type InternalClash = {
    pair: [string, string];
    winner: FamilyEvent;
    loser: FamilyEvent;
  };
  const internalClashes: InternalClash[] = [];

  for (let i = 0; i < events.length; i++) {
    for (let j = i + 1; j < events.length; j++) {
      const e1 = events[i];
      const e2 = events[j];

      const start1 = new Date(e1.start).getTime();
      const end1 = new Date(e1.end).getTime();
      const start2 = new Date(e2.start).getTime();
      const end2 = new Date(e2.end).getTime();

      const overlaps = Math.max(start1, start2) < Math.min(end1, end2);
      if (!overlaps) continue;

      const isClash = e1.person === e2.person || (!e1.movable && !e2.movable);
      if (!isClash) continue;

      const sortedPair: [string, string] =
        e1.id < e2.id ? [e1.id, e2.id] : [e2.id, e1.id];
      clashPairs.push(sortedPair);

      const comp = compareEvents(e1, e2);
      const winner = comp <= 0 ? e1 : e2;
      const loser = comp <= 0 ? e2 : e1;

      internalClashes.push({ pair: sortedPair, winner, loser });
    }
  }

  clashPairs.sort((a, b) => {
    if (a[0] !== b[0]) return a[0] < b[0] ? -1 : 1;
    return a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0;
  });

  internalClashes.sort((a, b) => {
    const compWinner = compareEvents(a.winner, b.winner);
    if (compWinner !== 0) return compWinner;
    return compareEvents(a.loser, b.loser);
  });

  const movedSet = new Set<string>();
  const moveMap = new Map<string, string>();

  for (const clash of internalClashes) {
    const { winner, loser } = clash;

    if (movedSet.has(winner.id) || movedSet.has(loser.id)) {
      continue;
    }

    if (!winner.movable && !loser.movable) {
      continue;
    }

    if (winner.movable && !loser.movable) {
      movedSet.add(winner.id);
      moveMap.set(winner.id, `${loser.title} لا يتأجل`);
    } else {
      movedSet.add(loser.id);
      moveMap.set(loser.id, `${winner.title} أهم`);
    }
  }

  const sortedEvents = [...events].sort((a, b) => {
    const timeA = new Date(a.start).getTime();
    const timeB = new Date(b.start).getTime();
    if (timeA !== timeB) return timeA - timeB;
    return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
  });

  const keep: string[] = [];
  const move: { id: string; reason: string }[] = [];

  for (const event of sortedEvents) {
    if (movedSet.has(event.id)) {
      move.push({
        id: event.id,
        reason: moveMap.get(event.id)!,
      });
    } else {
      keep.push(event.id);
    }
  }

  const C = clashPairs.length;
  const M = move.length;

  let summary = "";
  if (C === 0) {
    summary = "لا يوجد تعارض.";
  } else if (M === 0) {
    summary = `${toArabicIndic(C)} تعارض، ومحتاج قرارك.`;
  } else {
    summary = `${toArabicIndic(C)} تعارض، سنؤجل ${toArabicIndic(M)}.`;
  }

  return {
    clashes: clashPairs,
    keep,
    move,
    summary,
  };
}
