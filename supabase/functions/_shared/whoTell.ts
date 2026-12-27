export type Member = {
  id: string;
  role: "parent" | "adult" | "teen" | "child";
  caregiverIds: string[];
  sharesWith: string[];
};

export type Note = {
  aboutId: string;
  kind: "health" | "money" | "task" | "stock" | "schedule";
  urgency: number; // 0.0 - 1.0
  private: boolean;
};

/**
 * Determine which members should be told about a note.
 *
 * @param n The note.
 * @param members All members in the family.
 * @returns Sorted array of unique member ids that should receive the note.
 */
export function whoTell(n: Note, members: Member[]): string[] {
  const target = members.find((m) => m.id === n.aboutId);
  if (!target) return [];

  const memberIds = new Set<string>();

  const exists = (id: string) => members.some((m) => m.id === id);

  switch (target.role) {
    case "child": {
      const caregivers = target.caregiverIds.filter(exists);
      if (caregivers.length > 0) {
        caregivers.forEach((id) => memberIds.add(id));
      } else {
        members
          .filter((m) => m.role === "parent")
          .forEach((p) => memberIds.add(p.id));
      }
      break;
    }
    case "teen": {
      memberIds.add(target.id);
      if (n.urgency >= 0.8 || n.kind === "schedule") {
        target.caregiverIds.filter(exists).forEach((id) => memberIds.add(id));
      }
      break;
    }
    case "adult":
    case "parent": {
      memberIds.add(target.id);
      if (!n.private) {
        for (const shareId of target.sharesWith) {
          if (!exists(shareId)) continue;
          const shareIsCaregiver = target.caregiverIds.includes(shareId);
          const kindAllowed = n.kind !== "health" && n.kind !== "money";
          const urgentCaregiver = n.urgency >= 0.9 && shareIsCaregiver;
          if (kindAllowed || urgentCaregiver) {
            memberIds.add(shareId);
          }
        }
      }
      break;
    }
  }

  return Array.from(memberIds).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
}
