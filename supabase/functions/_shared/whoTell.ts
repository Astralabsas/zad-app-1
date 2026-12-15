export type Member = {
  id: string;
  role: "parent" | "adult" | "teen" | "child";
  caregiverIds: string[];
  sharesWith: string[];
};

export type Note = {
  aboutId: string;
  kind: "health" | "money" | "task" | "stock" | "schedule";
  urgency: number;
  private: boolean;
};

export function whoTell(n: Note, members: Member[]): string[] {
  const memberMap = new Map<string, Member>();
  for (const m of members) {
    memberMap.set(m.id, m);
  }

  const person = memberMap.get(n.aboutId);
  if (!person) {
    return [];
  }

  const recipients = new Set<string>();

  if (person.role === "child") {
    const validCaregivers = person.caregiverIds.filter((cid) => memberMap.has(cid));
    if (validCaregivers.length > 0) {
      for (const cid of validCaregivers) {
        recipients.add(cid);
      }
    } else {
      for (const m of members) {
        if (m.role === "parent") {
          recipients.add(m.id);
        }
      }
    }
  } else if (person.role === "teen") {
    recipients.add(person.id);
    if (n.urgency >= 0.8 || n.kind === "schedule") {
      for (const cid of person.caregiverIds) {
        if (memberMap.has(cid)) {
          recipients.add(cid);
        }
      }
    }
  } else {
    // "adult" or "parent"
    recipients.add(person.id);
    if (!n.private) {
      for (const sid of person.sharesWith) {
        if (!memberMap.has(sid)) continue;
        const notHealthOrMoney = n.kind !== "health" && n.kind !== "money";
        const urgentCaregiver = n.urgency >= 0.9 && person.caregiverIds.includes(sid);
        if (notHealthOrMoney || urgentCaregiver) {
          recipients.add(sid);
        }
      }
    }
  }

  return Array.from(recipients).sort();
}
