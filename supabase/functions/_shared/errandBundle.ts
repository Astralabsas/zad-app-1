export interface OpenErrand {
  id: string;
  item: string;
  place: string | null;
  runnerId: string | null;
  created_at: string;
}

export interface Trip {
  runnerId: string;
  place: string;
  errandIds: string[];
  line: string;
}

export function bundleErrands(
  errands: readonly OpenErrand[],
  minSize = 2,
): Trip[] {
  // Map key: `${runnerId}|${place.toLowerCase().trim()}`
  const groups = new Map<
    string,
    {
      runnerId: string;
      place: string;
      errands: OpenErrand[];
    }
  >();

  for (const errand of errands) {
    if (errand.runnerId === null || errand.place === null) {
      continue;
    }

    const trimmedPlace = errand.place.trim();
    if (trimmedPlace === "") {
      continue;
    }

    const key = `${errand.runnerId}|${trimmedPlace.toLowerCase()}`;

    const existing = groups.get(key);
    if (existing) {
      existing.errands.push(errand);
    } else {
      groups.set(key, {
        runnerId: errand.runnerId,
        place: trimmedPlace,
        errands: [errand],
      });
    }
  }

  const trips: Trip[] = [];

  for (const group of groups.values()) {
    if (group.errands.length < minSize) {
      continue;
    }

    // Sort by created_at ascending
    const sortedErrands = [...group.errands].sort((a, b) => {
      const timeA = new Date(a.created_at).getTime();
      const timeB = new Date(b.created_at).getTime();
      return timeA - timeB;
    });

    const errandIds = sortedErrands.map((e) => e.id);
    const items = sortedErrands.map((e) => e.item);
    const n = errandIds.length;
    const line = `${n} حاجات من ${group.place} في مشوار واحد: ${items.join("، ")}`;

    trips.push({
      runnerId: group.runnerId,
      place: group.place,
      errandIds,
      line,
    });
  }

  // Sort by group size desc, then place ascending
  trips.sort((a, b) => {
    const sizeA = a.errandIds.length;
    const sizeB = b.errandIds.length;
    if (sizeB !== sizeA) {
      return sizeB - sizeA;
    }
    return a.place.localeCompare(b.place);
  });

  return trips;
}
